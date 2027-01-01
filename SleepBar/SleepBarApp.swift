//
//  SleepBarApp.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import SwiftUI

@main
struct SleepBarApp: App {
    @StateObject private var timerManager = SleepTimerManager.shared
    @StateObject private var scheduler = SleepScheduler.shared

    init() {
        TelemetryManager.shared.track("app_launch")
        // Start the schedule now. SwiftUI can wait until the menu first opens.
        _ = SleepScheduler.shared

        // Check at every launch. After that, the updater checks on its own schedule.
        // A debug build keeps an old version number, so there it waits for
        // "Check for Updates…" in the menu.
        #if !DEBUG
        SparkleHelper.shared.checkAtLaunch()
        #endif
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(timerManager)
                .environmentObject(scheduler)
        } label: {
            MenuBarLabel()
                .environmentObject(timerManager)
        }
        .menuBarExtraStyle(.window)

        Window("About SleepBar", id: "about") {
            AboutView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Window("Activate SleepBar", id: "license") {
            LicenseView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        #if DEBUG
        Window("Developer Tools", id: "devtools") {
            DevMenuView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .keyboardShortcut("d", modifiers: [.command, .shift])
        #endif
    }
}
