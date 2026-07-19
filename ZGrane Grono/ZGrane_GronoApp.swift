//
//  ZGrane_GronoApp.swift
//  ZGrane Grono
//
//  Created by Grzegorz on 21/05/2026.
//

import SwiftUI

@main
struct ZGrane_GronoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @AppStorage("isLoggedIn") private var isLoggedIn = false

    var body: some Scene {
        WindowGroup {
            if isLoggedIn {
                ContentView()
            } else {
                ContentViewLogin(isLoggedIn: $isLoggedIn)
            }
        }
    }
}
