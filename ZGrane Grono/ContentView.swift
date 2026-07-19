//
//  ContentView.swift
//  ZGrane Grono
//
//  Created by Grzegorz on 21/05/2026.
//

import AVFoundation
import SwiftUI
import UIKit
import WebKit

struct ContentView: View {
    @State private var pwaURL = Self.makePWAURL(deviceId: PushRegistrationStore.deviceId)
    @State private var pushRegistrationObserver: NSObjectProtocol?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.accentColor
                .ignoresSafeArea(edges: .top)

            AppWebView(url: pwaURL)
                .ignoresSafeArea(edges: .bottom)

        }
        .preferredColorScheme(.dark)
        .onAppear(perform: startObservingPushRegistrationUpdates)
        .onDisappear(perform: stopObservingPushRegistrationUpdates)
    }

    private func startObservingPushRegistrationUpdates() {
        updatePWAURL()
        guard pushRegistrationObserver == nil else { return }

        pushRegistrationObserver = NotificationCenter.default.addObserver(
            forName: PushRegistrationStore.didUpdateNotification,
            object: nil,
            queue: .main
        ) { _ in
            updatePWAURL()
        }
    }

    private func stopObservingPushRegistrationUpdates() {
        guard let pushRegistrationObserver else { return }

        NotificationCenter.default.removeObserver(pushRegistrationObserver)
        self.pushRegistrationObserver = nil
    }

    private static func makePWAURL(deviceId: String?) -> URL {
        var components = URLComponents(string: "https://zgranegrono.pl")!
        var queryItems = [
            URLQueryItem(name: "mobile", value: "true"),
            URLQueryItem(name: "platform", value: "ios")
        ]

        if let deviceId, !deviceId.isEmpty {
            queryItems.append(URLQueryItem(name: "device_id", value: deviceId))
        }

        components.queryItems = queryItems
        return components.url!
    }

    private func updatePWAURL() {
        pwaURL = Self.makePWAURL(deviceId: PushRegistrationStore.deviceId)
        print("========== ZGRANE GRONO PWA URL ==========")
        print(pwaURL.absoluteString)
        print("==========================================")
    }
}

struct AppWebView: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        context.coordinator.requestCameraAccessIfConfigured()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.webView = webView
        context.coordinator.startObservingPushRegistrationUpdates()
        webView.uiDelegate = context.coordinator
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {

    }

    final class Coordinator: NSObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        private var pushRegistrationObserver: NSObjectProtocol?

        deinit {
            if let pushRegistrationObserver {
                NotificationCenter.default.removeObserver(pushRegistrationObserver)
            }
        }

        func startObservingPushRegistrationUpdates() {
            guard pushRegistrationObserver == nil else { return }

            pushRegistrationObserver = NotificationCenter.default.addObserver(
                forName: PushRegistrationStore.didUpdateNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let webView = self?.webView else { return }
                self?.publishPushRegistration(to: webView)
            }
        }

        func requestCameraAccessIfConfigured() {
            guard Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil else { return }
            AVCaptureDevice.requestAccess(for: .video) { _ in }
        }

        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            switch type {
            case .camera:
                decisionHandler(.grant)
            default:
                decisionHandler(.prompt)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            publishPushRegistration(to: webView)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard
                let body = message.body as? [String: Any],
                body["action"] as? String == "getPushRegistration",
                let requestId = body["requestId"] as? String,
                let webView = message.webView
            else {
                return
            }

            sendPushRegistrationResponse(to: webView, requestId: requestId)
        }

        private func sendPushRegistrationResponse(to webView: WKWebView, requestId: String) {
            guard
                let payload = pushRegistrationPayloadJSON(),
                let encodedRequestId = requestId.jsonStringLiteral
            else {
                return
            }
        }

        private func publishPushRegistration(to webView: WKWebView) {
            guard let payload = pushRegistrationPayloadJSON() else { return }
            webView.evaluateJavaScript("window.ZGraneGronoNative?._publishPushRegistration(\(payload));")
        }

        private func pushRegistrationPayloadJSON() -> String? {
            PushRegistrationStore.payloadJSON()
        }
    }
}

private extension String {
    var jsonStringLiteral: String? {
        guard
            let data = try? JSONSerialization.data(withJSONObject: [self]),
            let json = String(data: data, encoding: .utf8),
            json.hasPrefix("["),
            json.hasSuffix("]")
        else {
            return nil
        }

        return String(json.dropFirst().dropLast())
    }
}

#Preview {
    ContentView()
}
