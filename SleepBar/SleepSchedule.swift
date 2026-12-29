//
//  SleepSchedule.swift
//  SleepBar
//

import Combine
import Foundation

/// A bedtime that repeats on chosen nights.
struct SleepSchedule: Codable, Equatable {
    var isEnabled = false
    /// Calendar weekdays, 1 is Sunday. Each one names the night that starts on that day.
    var nights: Set<Int> = [2, 3, 4, 5, 6]
    var hour = 23
    var minute = 0

    /// A bedtime before this hour belongs to the night before, so Monday at
    /// 12:30 AM is late on Monday night, which is Tuesday on the calendar.
    static let earlyMorningEndHour = 5

    /// The first bedtime after `now`, or nil when no night is chosen.
    func nextBedtime(after now: Date, calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        // Start at yesterday, because last night's bedtime can be early today.
        for offset in -1...7 {
            guard let night = calendar.date(byAdding: .day, value: offset, to: today),
                  nights.contains(calendar.component(.weekday, from: night)),
                  let day = calendar.date(byAdding: .day, value: hour < Self.earlyMorningEndHour ? 1 : 0, to: night),
                  let bedtime = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  bedtime > now else { continue }
            return bedtime
        }
        return nil
    }
}

/// Starts the sleep timer ahead of each scheduled bedtime while SleepBar runs.
final class SleepScheduler: ObservableObject {
    static let shared = SleepScheduler(timerManager: .shared)

    /// The countdown starts this long before bedtime, or earlier for a longer alert.
    static let countdownLead: TimeInterval = 30 * 60
    /// With less time than this left, skip the night. The Mac was probably just
    /// woken, and it must not go back to sleep in front of the user.
    static let minimumNotice: TimeInterval = 60

    @Published private(set) var schedule: SleepSchedule

    private let timerManager: SleepTimerManager
    private let canUseApp: () -> Bool
    private let defaults: UserDefaults
    private var pollTimer: Timer?
    private var endDateChanged: AnyCancellable?

    /// The bedtime of the countdown that the schedule started and that still runs.
    private var runningBedtime: Date?
    /// The last bedtime that needs no countdown any more. Stored, so that a
    /// relaunch does not bring back a countdown that the user cancelled.
    private var handledBedtime: Date? {
        get { defaults.object(forKey: "handledBedtime") as? Date }
        set { defaults.set(newValue, forKey: "handledBedtime") }
    }

    /// The new end time of tonight's countdown after the user extended it.
    /// Stored, so that a relaunch keeps the extra time.
    private var extendedEnd: Date? {
        get { defaults.object(forKey: "extendedBedtimeEnd") as? Date }
        set { defaults.set(newValue, forKey: "extendedBedtimeEnd") }
    }

    init(timerManager: SleepTimerManager,
         canUseApp: @escaping () -> Bool = { LicenseManager.shared.canUseApp }) {
        self.timerManager = timerManager
        self.canUseApp = canUseApp
        self.defaults = timerManager.defaults
        schedule = timerManager.defaults.data(forKey: "sleepSchedule")
            .flatMap { try? JSONDecoder().decode(SleepSchedule.self, from: $0) } ?? SleepSchedule()

        endDateChanged = timerManager.$endDate
            .sink { [weak self] end in
                guard let self, let bedtime = self.runningBedtime else { return }
                self.handledBedtime = bedtime
                self.extendedEnd = end
                if end == nil { self.runningBedtime = nil }
            }
        resumeExtendedCountdown()
        updatePolling()
    }

    nonisolated deinit {
        pollTimer?.invalidate()
    }

    private func resumeExtendedCountdown() {
        guard let end = extendedEnd else { return }
        guard schedule.isEnabled, canUseApp(), end.timeIntervalSinceNow >= Self.minimumNotice else {
            extendedEnd = nil
            return
        }
        timerManager.startScheduledTimer(until: end)
        runningBedtime = handledBedtime
    }

    func save(_ newSchedule: SleepSchedule) {
        schedule = newSchedule
        defaults.set(try? JSONEncoder().encode(newSchedule), forKey: "sleepSchedule")
        updatePolling()
    }

    /// How long before bedtime the countdown starts.
    var lead: TimeInterval {
        max(Self.countdownLead, timerManager.warningEnabled ? timerManager.warningThreshold : 0)
    }

    /// The next bedtime that `schedule` still acts on. Skips tonight when the user
    /// cancelled its countdown or chose a timer instead.
    func upcomingBedtime(of schedule: SleepSchedule, after now: Date = Date(),
                         calendar: Calendar = .current) -> Date? {
        let next = schedule.nextBedtime(after: now, calendar: calendar)
        guard let next, next == handledBedtime else { return next }
        return schedule.nextBedtime(after: next, calendar: calendar)
    }

    // A poll needs no special case for sleep, a clock change or a new time zone.
    private func updatePolling() {
        pollTimer?.invalidate()
        pollTimer = nil
        guard schedule.isEnabled else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.check()
        }
        pollTimer?.tolerance = 5
        check()
    }

    func check(now: Date = Date(), calendar: Calendar = .current) {
        guard schedule.isEnabled, canUseApp(),
              let bedtime = schedule.nextBedtime(after: now, calendar: calendar),
              bedtime != handledBedtime, bedtime != runningBedtime else { return }

        let remaining = bedtime.timeIntervalSince(now)
        guard remaining <= lead, remaining >= Self.minimumNotice else { return }

        guard !timerManager.isActive else {
            // The user already chose a timer for tonight. Leave it alone. A timer
            // that ended while the Mac slept is no such choice. Its next tick
            // clears it, and the check after that starts the countdown.
            if let end = timerManager.endDate, end > Date() { handledBedtime = bedtime }
            return
        }

        timerManager.startScheduledTimer(until: bedtime)
        if timerManager.isActive { runningBedtime = bedtime }
    }
}
