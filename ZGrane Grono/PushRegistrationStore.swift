import Foundation

enum PushRegistrationStore {
    static let didUpdateNotification = Notification.Name("PushRegistrationStore.didUpdateNotification")

    private enum DefaultsKey {
        static let deviceId = "zgranegrono.device_id"
        static let fcmToken = "zgranegrono.fcm_token"
    }

    static var deviceId: String? {
        UserDefaults.standard.string(forKey: DefaultsKey.deviceId)
    }

    static var fcmToken: String? {
        UserDefaults.standard.string(forKey: DefaultsKey.fcmToken)
    }

    static func updateDeviceId(_ deviceId: String?) {
        let defaults = UserDefaults.standard

        if let deviceId, !deviceId.isEmpty {
            defaults.set(deviceId, forKey: DefaultsKey.deviceId)
        } else {
            defaults.removeObject(forKey: DefaultsKey.deviceId)
        }

        NotificationCenter.default.post(name: didUpdateNotification, object: nil)
    }

    static func updateFCMToken(_ token: String?) {
        let defaults = UserDefaults.standard

        if let token, !token.isEmpty {
            defaults.set(token, forKey: DefaultsKey.fcmToken)
        } else {
            defaults.removeObject(forKey: DefaultsKey.fcmToken)
        }

        NotificationCenter.default.post(name: didUpdateNotification, object: nil)
    }

    static func payloadJSON() -> String? {
        let payload: [String: Any] = [
            "device_id": deviceId ?? NSNull(),
            "fcm_token": fcmToken ?? NSNull()
        ]

        guard
            JSONSerialization.isValidJSONObject(payload),
            let data = try? JSONSerialization.data(withJSONObject: payload),
            let json = String(data: data, encoding: .utf8)
        else {
            return nil
        }

        return json
    }
}
