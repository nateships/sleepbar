//
//  SleepTimerManager.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import Foundation
import SwiftUI
import Combine
import AppKit

enum SleepMode: String, CaseIterable {
    case system = "System"
    case display = "Display Only"
}

/// What started a timer, for the analytics.
enum TimerStart: String {
    case manual, media, schedule, shortcut
}

class SleepTimerManager: ObservableObject {
    static let shared = SleepTimerManager()

    @Published var isActive = false
    @Published var timeRemaining: TimeInterval = 0
    @Published var timeRemainingText = ""
    @Published var sleepMode: SleepMode = .system
    @Published var warningThreshold: TimeInterval = 60 // 1 minute default
    @Published var warningEnabled: Bool = true // Alert enabled by default
    @Published var isAlertTimeInvalid: Bool = false // Tracks if alert time exceeds timer duration

    private var timer: Timer?
    /// Held while a timer runs, so that App Nap does not slow the countdown.
    private var activity: NSObjectProtocol?
    @Published var endDate: Date?
    private var hasShownWarning = false
    /// After a snooze inside the alert time, the alert comes back with this much time left.
    private var snoozedAlertTime: TimeInterval?
    private var asleepAtLastTick: TimeInterval = 0

    /// Tests set this to observe timer expiry without putting the Mac to sleep.
    var sleepAction: ((SleepMode) -> Void)?

    /// Total time the Mac has spent asleep since it started. Tests replace it.
    var asleepClock: () -> TimeInterval = {
        // The first clock counts while the Mac sleeps, the second does not.
        let sinceBoot = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        let awake = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        return (Double(sinceBoot) - Double(awake)) / 1_000_000_000
    }

    let defaults: UserDefaults
    private let warningThresholdKey = "warningThreshold"
    private let warningEnabledKey = "warningEnabled"
    private let sleepModeKey = "sleepMode"

    convenience init() {
        self.init(defaults: .standard)
    }

    nonisolated deinit {
        timer?.invalidate()
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults

        if defaults.object(forKey: warningThresholdKey) != nil {
            warningThreshold = defaults.double(forKey: warningThresholdKey)
        }

        if defaults.object(forKey: warningEnabledKey) != nil {
            warningEnabled = defaults.bool(forKey: warningEnabledKey)
        }

        if let savedModeString = defaults.string(forKey: sleepModeKey),
           let savedMode = SleepMode(rawValue: savedModeString) {
            sleepMode = savedMode
        }
    }

    func setSleepMode(_ mode: SleepMode) {
        sleepMode = mode
        defaults.set(mode.rawValue, forKey: sleepModeKey)
    }

    /// Follows the time zone and clock format of the Mac. A shared DateFormatter
    /// would keep the ones from its first use, and the app can run for weeks.
    static func timeText(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    var targetTimeText: String {
        guard let endDate = endDate else { return "" }
        return Self.timeText(endDate)
    }

    func setWarningThreshold(seconds: TimeInterval) {
        warningThreshold = seconds
        defaults.set(seconds, forKey: warningThresholdKey)
    }

    func setWarningEnabled(_ enabled: Bool) {
        warningEnabled = enabled
        defaults.set(enabled, forKey: warningEnabledKey)
    }

    func startTimer(minutes: Int) {
        startTimer(seconds: TimeInterval(minutes * 60))
    }

    func startTimer(seconds: TimeInterval, startedBy: TimerStart = .manual) {
        beginTimer(endDate: Date().addingTimeInterval(seconds), duration: seconds, startedBy: startedBy)
    }

    func startTimer(until targetDate: Date, startedBy: TimerStart = .manual) {
        let duration = targetDate.timeIntervalSinceNow
        guard duration > 0 else { return }
        beginTimer(endDate: targetDate, duration: duration, startedBy: startedBy)
    }

    /// Starts the countdown of the bedtime schedule. Nobody is there to correct
    /// an alert that is longer than the timer, so the alert shows at once instead.
    func startScheduledTimer(until bedtime: Date) {
        let duration = bedtime.timeIntervalSinceNow
        guard duration > 0 else { return }
        beginTimer(endDate: bedtime, duration: duration, startedBy: .schedule, requiresAlertFits: false)
    }

    private func beginTimer(endDate newEndDate: Date, duration: TimeInterval, startedBy: TimerStart,
                            requiresAlertFits: Bool = true) {
        if requiresAlertFits && warningEnabled && warningThreshold >= duration {
            isAlertTimeInvalid = true
            return
        }

        isAlertTimeInvalid = false
        // A shortcut can replace a timer while its alert is open. Only a running
        // timer has an alert. Do not touch the window otherwise: the schedule can
        // start a timer during launch, before AppKit is ready to create a window.
        if isActive { SleepWarningWindow.shared.hide() }
        endDate = newEndDate
        timeRemaining = duration
        isActive = true
        hasShownWarning = false
        snoozedAlertTime = nil
        asleepAtLastTick = asleepClock()

        TelemetryManager.shared.track("timer_start", TelemetryDetails(
            startedBy: startedBy.rawValue, durationSeconds: duration, sleepMode: sleepMode.rawValue))

        updateTimeRemaining()

        timer?.invalidate()
        let ticker = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateTimeRemaining()
        }
        ticker.tolerance = 0.1
        // Keep counting while a menu is open or the alert is dragged.
        RunLoop.main.add(ticker, forMode: .common)
        timer = ticker
        if activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Sleep timer")
        }
    }

    func cancelTimer(userInitiated: Bool = true) {
        if userInitiated && isActive {
            TelemetryManager.shared.track("timer_cancel", TelemetryDetails(secondsLeft: timeRemaining))
        }
        timer?.invalidate()
        timer = nil
        isActive = false
        timeRemaining = 0
        timeRemainingText = ""
        endDate = nil
        hasShownWarning = false
        // The menu can cancel the timer while the alert is open.
        SleepWarningWindow.shared.hide()
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
        }
        activity = nil
    }

    func snoozeTimer(minutes: Int) {
        guard let currentEndDate = endDate else { return }
        let newEndDate = currentEndDate.addingTimeInterval(TimeInterval(minutes * 60))
        endDate = newEndDate
        hasShownWarning = false
        // With less time left than the alert time, the alert would come straight
        // back. Show it again when the added minutes are over, and at least a
        // minute before the end.
        snoozedAlertTime = newEndDate.timeIntervalSinceNow > warningThreshold
            ? nil : max(currentEndDate.timeIntervalSinceNow, 60)
        SleepWarningWindow.shared.hide()
        // Show the new time now, not at the next tick.
        timeRemaining = newEndDate.timeIntervalSinceNow
        timeRemainingText = formatTimeRemaining(timeRemaining)
        TelemetryManager.shared.track("snooze", TelemetryDetails(snoozeMinutes: minutes))
    }

    private func updateTimeRemaining() {
        guard let endDate = endDate else {
            cancelTimer(userInitiated: false)
            return
        }

        let remaining = endDate.timeIntervalSinceNow
        let asleep = asleepClock()
        let sleptSinceLastTick = asleep - asleepAtLastTick > 1
        asleepAtLastTick = asleep

        if remaining <= 0 {
            cancelTimer(userInitiated: false)
            // The Mac was already asleep at the end time and someone has just
            // woken it. Do not send it back to sleep.
            if !sleptSinceLastTick {
                executeSleep()
            }
        } else {
            timeRemaining = remaining
            timeRemainingText = formatTimeRemaining(remaining)

            // Show warning if enabled and threshold reached
            if warningEnabled && !hasShownWarning && remaining <= (snoozedAlertTime ?? warningThreshold) {
                hasShownWarning = true
                showWarningWindow()
            }
        }
    }

    private func showWarningWindow() {
        TelemetryManager.shared.track("warning_shown", TelemetryDetails(alertSeconds: warningThreshold))
        DispatchQueue.main.async { [weak self] in
            // A shortcut can replace the timer before this runs. The new timer has
            // not reached its alert yet, so hasShownWarning is false again.
            guard let self, self.isActive, self.hasShownWarning else { return }

            SleepWarningWindow.shared.show(
                timerManager: self,
                onCancel: { [weak self] in
                    self?.cancelTimer()
                    SleepWarningWindow.shared.hide()
                },
                onSnooze: { [weak self] minutes in
                    self?.snoozeTimer(minutes: minutes)
                    SleepWarningWindow.shared.hide()
                },
                onSleepNow: { [weak self] in
                    self?.cancelTimer(userInitiated: false)
                    SleepWarningWindow.shared.hide()
                    self?.executeSleep()
                }
            )
        }
    }

    func formatTimeRemaining(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }

    func executeSleep() {
        TelemetryManager.shared.track("timer_complete", TelemetryDetails(sleepMode: sleepMode.rawValue))

        SleepWarningWindow.shared.hide()

        if let sleepAction {
            sleepAction(sleepMode)
            return
        }

        switch sleepMode {
        case .system:
            putSystemToSleep()
        case .display:
            putDisplayToSleep()
        }
    }

    private func putSystemToSleep() {
        Task {
            await ejectExternalDrives()
            runPmset(arguments: ["sleepnow"])
        }
    }

    private func ejectExternalDrives() async {
        let fileManager = FileManager.default
        let workspace = NSWorkspace.shared

        guard let volumes = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: [
            .volumeIsRemovableKey,
            .volumeIsEjectableKey,
            .volumeIsInternalKey
        ], options: [.skipHiddenVolumes]) else {
            return
        }

        for volume in volumes {
            do {
                let resourceValues = try volume.resourceValues(forKeys: [
                    .volumeIsRemovableKey,
                    .volumeIsEjectableKey,
                    .volumeIsInternalKey
                ])

                let isInternal = resourceValues.volumeIsInternal ?? true
                let isEjectable = resourceValues.volumeIsEjectable ?? false
                let isRemovable = resourceValues.volumeIsRemovable ?? false

                if (!isInternal || isEjectable || isRemovable) && volume.path != "/" {
                    try workspace.unmountAndEjectDevice(at: volume)
                    print("Ejected volume: \(volume.path)")
                }
            } catch {
                print("Error ejecting volume \(volume.path): \(error)")
            }
        }
    }

    private func putDisplayToSleep() {
        runPmset(arguments: ["displaysleepnow"])
    }

    private func runPmset(arguments: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            task.arguments = arguments
            task.standardError = Pipe()
            task.standardOutput = Pipe()

            do {
                try task.run()
                task.waitUntilExit()
            } catch {
                print("pmset \(arguments.joined(separator: " ")) failed: \(error)")
            }
        }
    }
}
