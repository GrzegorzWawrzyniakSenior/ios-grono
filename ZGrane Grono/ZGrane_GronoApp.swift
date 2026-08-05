//
//  ZGrane_GronoApp.swift
//  ZGrane Grono
//
//  Created by Grzegorz on 21/05/2026.
//

import SwiftUI
import Network
import Combine

@main
struct ZGrane_GronoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var connectivityMonitor = ConnectivityMonitor()
    @State private var showLostConnectionAlert = false
    @State private var lastConnectivityState: Bool?

    @AppStorage("isLoggedIn") private var isLoggedIn = false
    @AppStorage("accessToken") private var accessToken = ""
    @AppStorage("userRole") private var userRole = ""

    private var isAuthenticated: Bool {
        isLoggedIn || !accessToken.isEmpty
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if connectivityMonitor.isConnected {
                    if isAuthenticated {
                        ContentView()
                    } else {
                        ContentViewLogin(isLoggedIn: $isLoggedIn)
                    }
                } else {
                    
                    if isAuthenticated {
                        ContentViewQRCode()
                    } else {
                        ContentViewLogin(isLoggedIn: $isLoggedIn)
                    }
                }
            }
            .environmentObject(connectivityMonitor)
            .id("\(connectivityMonitor.isConnected)-\(isAuthenticated)")
            .onAppear {
                lastConnectivityState = connectivityMonitor.isConnected
            }
            .onChange(of: connectivityMonitor.isConnected) { _, isConnected in
                if lastConnectivityState == true && !isConnected {
                    showLostConnectionAlert = true
                }
                lastConnectivityState = isConnected
            }
            .alert("Utracono połączenie z internetem.", isPresented: $showLostConnectionAlert) {
                Button("OK", role: .cancel) { }
            }
        }
    }
}

final class ConnectivityMonitor: ObservableObject {

    @Published var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "ConnectivityMonitorQueue")
    private var probeTimerCancellable: AnyCancellable?
    private var isProbing = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }

            if path.status == .satisfied {
                self.probeInternetReachability()
            } else {
                DispatchQueue.main.async {
                    self.isConnected = false
                }
            }
        }
        monitor.start(queue: queue)

        // Periodic probe catches "Wi-Fi connected but internet gone" cases
        // where NWPathMonitor status may stay satisfied.
        probeTimerCancellable = Timer.publish(every: 4.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.evaluateConnectivity()
            }

        evaluateConnectivity()
    }

    deinit {
        probeTimerCancellable?.cancel()
        monitor.cancel()
    }

    private func evaluateConnectivity() {
        let path = monitor.currentPath
        guard path.status == .satisfied else {
            DispatchQueue.main.async {
                self.isConnected = false
            }
            return
        }

        probeInternetReachability()
    }

    private func probeInternetReachability() {
        guard !isProbing else { return }
        isProbing = true

        var request = URLRequest(url: URL(string: "https://zgranegrono.pl")!)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 4.0
        request.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            guard let self else { return }

            let reachable = (response as? HTTPURLResponse) != nil && error == nil

            DispatchQueue.main.async {
                self.isConnected = reachable
                self.isProbing = false
            }
        }.resume()
    }
}

