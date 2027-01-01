//
//  SleepIntents.swift
//  SleepBar
//

import AppIntents
import Foundation

// The actions that SleepBar adds to the Shortcuts app. macOS starts SleepBar in
// the background when it is not running.

nonisolated enum SleepIntentError: Error, Equatable, CustomLocalizedStringResourceConvertible {
    case locked
    case alertTooLong(minutes: Int)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .locked:
            "Your SleepBar trial has ended. Open SleepBar to activate a license."
        case .alertTooLong(let minutes):
            "The pre-sleep alert is set to \(minutes) min. Choose a longer timer, or shorten or turn off the alert in SleepBar."
        }
    }
}

extension SleepTimerManager {
    /// Starts a timer, or replaces the running one. Unlike the menu, a shortcut
    /// has no place to show why a timer did not start, so this throws.
    func startFromShortcut(minutes: Int, canUseApp: Bool = LicenseManager.shared.canUseApp) throws {
        guard canUseApp else { throw SleepIntentError.locked }
        let duration = TimeInterval(minutes * 60)
        guard !warningEnabled || warningThreshold < duration else {
            throw SleepIntentError.alertTooLong(minutes: Int(warningThreshold / 60))
        }
        startTimer(seconds: duration, startedBy: .shortcut)
    }

    /// Rounded up, so that a running timer never reports 0.
    var minutesLeft: Int {
        guard let endDate else { return 0 }
        return max(1, Int((endDate.timeIntervalSinceNow / 60).rounded(.up)))
    }
}

// Not marked nonisolated, because Swift 6 does not allow that for the storage of
// @Parameter. AppIntent is Sendable, so the type is nonisolated anyway (SE-0466).
struct StartSleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Sleep Timer"
    static let description = IntentDescription(
        "Puts your Mac or its display to sleep after a number of minutes. Replaces a timer that is already running.")

    @Parameter(title: "Minutes", inclusiveRange: (1, 1439), requestValueDialog: "In how many minutes?")
    var minutes: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Start a sleep timer for \(\.$minutes) minutes")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let manager = SleepTimerManager.shared
        try manager.startFromShortcut(minutes: minutes)
        return .result(dialog: manager.sleepMode == .system
                       ? "Your Mac will sleep at \(manager.targetTimeText)."
                       : "Your display will sleep at \(manager.targetTimeText).")
    }
}

nonisolated struct CancelSleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Cancel Sleep Timer"
    static let description = IntentDescription("Cancels the running sleep timer.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let manager = SleepTimerManager.shared
        guard manager.isActive else { return .result(dialog: "No sleep timer is running.") }
        manager.cancelTimer()
        return .result(dialog: "Sleep timer cancelled.")
    }
}

nonisolated struct GetSleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Time Left on Sleep Timer"
    static let description = IntentDescription(
        "Returns the minutes left on the sleep timer, or 0 when no timer is running.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let manager = SleepTimerManager.shared
        let minutes = manager.minutesLeft
        return .result(value: minutes, dialog: minutes == 0
                       ? "No sleep timer is running."
                       : "\(minutes) min left. The timer ends at \(manager.targetTimeText).")
    }
}

// Apple's guidelines say that macOS does not support App Shortcuts, so do not
// count on Siri knowing these phrases on a Mac. Siri can run a shortcut that
// someone made with the actions, by its name.
nonisolated struct SleepShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartSleepTimerIntent(),
            phrases: [
                "Start a \(.applicationName) timer",
                "Set a \(.applicationName) timer",
                "Start a sleep timer with \(.applicationName)"
            ],
            shortTitle: "Start Sleep Timer",
            systemImageName: "moon.zzz"
        )
        AppShortcut(
            intent: CancelSleepTimerIntent(),
            phrases: [
                "Cancel the \(.applicationName) timer",
                "Stop the \(.applicationName) timer"
            ],
            shortTitle: "Cancel Sleep Timer",
            systemImageName: "xmark.circle"
        )
        AppShortcut(
            intent: GetSleepTimerIntent(),
            phrases: [
                "How much time is left on \(.applicationName)",
                "Check the \(.applicationName) timer"
            ],
            shortTitle: "Time Left",
            systemImageName: "clock"
        )
    }
}
