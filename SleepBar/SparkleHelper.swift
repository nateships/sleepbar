//
//  SparkleHelper.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import Foundation
import Combine
import Sparkle

class SparkleHelper: ObservableObject {
    static let shared = SparkleHelper()

    private let updaterController: SPUStandardUpdaterController

    private init() {
        updaterController = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: UpdateNotice.shared
        )
        // Info.plist holds the defaults: automatic checks, every 3 hours.
        // Setting them here would overwrite the user's own preference at each launch.
    }

    /// Call this only at launch, when the updater has just started. Later calls
    /// can interfere with Sparkle's own schedule.
    func checkAtLaunch() {
        guard automaticallyChecksForUpdates else { return }
        updaterController.updater.checkForUpdatesInBackground()
    }

    /// Opens the update window in front, also for an update that UpdateNotice holds back.
    func checkForUpdates() {
        updaterController.checkForUpdates(nil)
    }

    var canCheckForUpdates: Bool {
        return updaterController.updater.canCheckForUpdates
    }

    var automaticallyChecksForUpdates: Bool {
        get {
            return updaterController.updater.automaticallyChecksForUpdates
        }
        set {
            updaterController.updater.automaticallyChecksForUpdates = newValue
        }
    }

    var updateCheckInterval: TimeInterval {
        get {
            return updaterController.updater.updateCheckInterval
        }
        set {
            updaterController.updater.updateCheckInterval = newValue
        }
    }
}

/// Keeps an update from a background check quiet: no window opens. The menu bar
/// icon and the panel show the update until the user decides what to do with it.
class UpdateNotice: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
    static let shared = UpdateNotice()

    @Published var availableVersion: String?

    var supportsGentleScheduledUpdateReminders: Bool { true }

    // Sparkle calls this for background checks only. "Check for Updates…" always opens the window.
    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        if !handleShowingUpdate { availableVersion = update.displayVersionString }
    }

    func standardUserDriverWillFinishUpdateSession() {
        availableVersion = nil
    }
}
