//
//  ContentView.swift
//  ZGrane Grono
//
//  Created by Grzegorz on 21/05/2026.
//

import AVFoundation
import SwiftUI
import WebKit

struct ContentView: View {
    private let pwaURL = URL(string: "https://zgranegrono.pl?mobile=true&os=ios")!

    var body: some View {
        ZStack {
            Color.accentColor
                .ignoresSafeArea(edges: .top)

            AppWebView(url: pwaURL)
                .ignoresSafeArea(edges: .bottom)
        }
        .preferredColorScheme(.dark)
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
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKUIDelegate {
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
    }
}

#Preview {
    ContentView()
}
