import FirebaseCore
import FirebaseInstallations
import FirebaseMessaging
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseApp.configure()
        print("========== ZGRANE GRONO PUSH DEBUG ==========")
        print("Firebase configured. FCM token will be requested after APNs registration succeeds.")

        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self
        refreshInstallationID()

        requestNotificationPermission(application: application)
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        print("========== ZGRANE GRONO PUSH DEBUG ==========")
        print("APNs device token received. Requesting FCM token...")
        Messaging.messaging().apnsToken = deviceToken
        logCurrentFCMToken(context: "after APNs registration")
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("========== ZGRANE GRONO PUSH DEBUG ==========")
        print("APNs registration failed: \(error.localizedDescription)")
        PushRegistrationStore.updateFCMToken(nil)
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        logFCMToken(fcmToken, context: "Firebase Messaging delegate")
        PushRegistrationStore.updateFCMToken(fcmToken)
        registerPushIdentity(fcmToken: fcmToken)
    }


    private func registerPushIdentity(fcmToken: String?) {
        guard let fcmToken, !fcmToken.isEmpty else { return }

        Installations.installations().installationID { installationID, error in
            if let error {
                print("Failed to get Firebase Installation ID: \(error.localizedDescription)")
                return
            }

            guard let installationID, !installationID.isEmpty else { return }
            PushRegistrationStore.updateDeviceId(installationID)

            print("Installation ID: \(installationID)")
            print("FCM Token: \(fcmToken)")
            

            // Send both values to the backend API here
            let url = URL(string: "https://zgranegrono.pl/api/mobile/register")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("application/json", forHTTPHeaderField: "accept")
            let payload: [String: String] = [
                "device_id": installationID,
                "fsm": fcmToken
            ]
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
            } catch {
                print("Failed to encode registration payload: \(error.localizedDescription)")
                return
            }
            let task = URLSession.shared.dataTask(with: request) { data, response, error in
                if let error {
                    print("Registration POST failed: \(error.localizedDescription)")
                    return
                }
                if let httpResponse = response as? HTTPURLResponse {
                    print("Registration POST HTTP status: \(httpResponse.statusCode)")
                }
                if let data, let responseString = String(data: data, encoding: .utf8) {
                    print("Registration POST response: \(responseString)")
                }
            }
            task.resume()
        }
    }

    private func refreshInstallationID() {
        Installations.installations().installationID { installationID, error in
            if let error {
                print("Failed to get Firebase Installation ID: \(error.localizedDescription)")
                return
            }

            PushRegistrationStore.updateDeviceId(installationID)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound, .badge]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        Messaging.messaging().appDidReceiveMessage(userInfo)

        guard shouldDisplayLocalNotification(for: userInfo) else {
            completionHandler(.noData)
            return
        }

        displayLocalNotification(from: userInfo) { displayed in
            completionHandler(displayed ? .newData : .failed)
        }
    }

    private func requestNotificationPermission(application: UIApplication) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            print("========== ZGRANE GRONO PUSH DEBUG ==========")

            if let error {
                print("Notification permission error: \(error.localizedDescription)")
            }

            print("Notification permission granted: \(granted)")
            guard granted else { return }

            DispatchQueue.main.async {
                print("Registering for remote notifications...")
                application.registerForRemoteNotifications()
            }
        }
    }

    private func logCurrentFCMToken(context: String) {
        Messaging.messaging().token { token, error in
            if let error {
                print("========== ZGRANE GRONO FCM TOKEN ERROR ==========")
                print("Context: \(context)")
                print(error.localizedDescription)
                print("==================================================")
                return
            }

            self.logFCMToken(token, context: context)
            PushRegistrationStore.updateFCMToken(token)
            self.registerPushIdentity(fcmToken: token)
        }
    }

    private func logFCMToken(_ token: String?, context: String) {
        print("========== ZGRANE GRONO FCM TOKEN ==========")
        print("Context: \(context)")

        if let token, !token.isEmpty {
            print(token)
        } else {
            print("Unavailable yet. Run on a real iPhone, allow notifications, and wait for APNs registration.")
        }

        print("============================================")
    }

    private func shouldDisplayLocalNotification(for userInfo: [AnyHashable: Any]) -> Bool {
        guard notificationContent(from: userInfo) != nil else { return false }

        if let aps = userInfo["aps"] as? [String: Any], aps["alert"] != nil {
            return false
        }

        return true
    }

    private func displayLocalNotification(
        from userInfo: [AnyHashable: Any],
        completion: @escaping (Bool) -> Void
    ) {
        guard let contentValues = notificationContent(from: userInfo) else {
            completion(false)
            return
        }

        let content = UNMutableNotificationContent()
        content.title = contentValues.title
        content.body = contentValues.body
        content.sound = .default
        content.userInfo = userInfo

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            completion(error == nil)
        }
    }

    private func notificationContent(from userInfo: [AnyHashable: Any]) -> (title: String, body: String)? {
        let title = stringValue(for: "title", in: userInfo)
            ?? nestedStringValue(for: "title", nestedUnder: "notification", in: userInfo)
            ?? nestedStringValue(for: "title", nestedUnder: "aps.alert", in: userInfo)
        let body = stringValue(for: "body", in: userInfo)
            ?? nestedStringValue(for: "body", nestedUnder: "notification", in: userInfo)
            ?? nestedStringValue(for: "body", nestedUnder: "aps.alert", in: userInfo)

        guard
            let title,
            let body,
            !title.isEmpty,
            !body.isEmpty
        else {
            return nil
        }

        return (title, body)
    }

    private func stringValue(for key: String, in dictionary: [AnyHashable: Any]) -> String? {
        dictionary[key] as? String
    }

    private func nestedStringValue(
        for key: String,
        nestedUnder keyPath: String,
        in dictionary: [AnyHashable: Any]
    ) -> String? {
        let keys = keyPath.split(separator: ".").map(String.init)
        var current: Any? = dictionary

        for key in keys {
            current = (current as? [AnyHashable: Any])?[key]
        }

        return (current as? [AnyHashable: Any])?[key] as? String
    }
}
