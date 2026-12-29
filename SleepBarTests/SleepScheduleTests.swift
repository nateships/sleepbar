import XCTest
@testable import SleepBar

@MainActor
final class SleepScheduleTests: XCTestCase {

    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
    }

    /// March 2026. The 9th is a Monday, and DST starts on the 8th at 2:00 AM.
    private func march(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }

    private func next(_ schedule: SleepSchedule, after now: Date) -> Date? {
        schedule.nextBedtime(after: now, calendar: calendar)
    }

    func testWeeknight_isTonight() {
        XCTAssertEqual(next(SleepSchedule(), after: march(9, 20)), march(9, 23))
    }

    func testAfterBedtime_isTomorrow() {
        XCTAssertEqual(next(SleepSchedule(), after: march(9, 23)), march(10, 23))
    }

    func testFridayAfterBedtime_skipsTheWeekend() {
        XCTAssertEqual(next(SleepSchedule(), after: march(13, 23, 30)), march(16, 23))
    }

    func testSingleNight_afterBedtime_isNextWeek() {
        XCTAssertEqual(next(SleepSchedule(nights: [2]), after: march(9, 23, 30)), march(16, 23))
    }

    func testEarlyMorningBedtime_belongsToTheNightBefore() {
        let schedule = SleepSchedule(nights: [2], hour: 0, minute: 30)
        XCTAssertEqual(next(schedule, after: march(9, 0, 15)), march(10, 0, 30), "Sunday night is not chosen")
        XCTAssertEqual(next(schedule, after: march(10, 0, 15)), march(10, 0, 30))
        XCTAssertEqual(next(schedule, after: march(10, 0, 30)), march(17, 0, 30))
    }

    func testNoNights_isNil() {
        XCTAssertNil(next(SleepSchedule(nights: []), after: march(9, 20)))
    }

    func testBedtimeSkippedByDST_movesPastTheGap() {
        // Saturday night at 2:30 AM does not exist on the 8th.
        let bedtime = next(SleepSchedule(nights: [7], hour: 2, minute: 30), after: march(8, 1))!
        XCTAssertEqual(bedtime.timeIntervalSince(march(8, 3)), 0, accuracy: 1800)
        XCTAssertEqual(calendar.component(.day, from: bedtime), 8)
    }
}

@MainActor
final class SleepSchedulerTests: XCTestCase {

    private var defaults: UserDefaults!
    private var manager: SleepTimerManager!
    private var scheduler: SleepScheduler!
    private var canUseApp = true
    private let suiteName = "SleepSchedulerTests"
    /// Whole minutes from now, because a schedule has no seconds.
    private var bedtime: Date!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        manager = SleepTimerManager(defaults: defaults)
        manager.sleepAction = { _ in XCTFail("The Mac must not sleep in these tests") }
        canUseApp = true
        scheduler = makeScheduler()
        // Two hours ahead is outside the lead, so that saving starts nothing.
        let ahead = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute],
                                                    from: Date().addingTimeInterval(2 * 3600))
        bedtime = Calendar.current.date(from: ahead)!
    }

    override func tearDown() {
        manager.cancelTimer()
        defaults.removePersistentDomain(forName: suiteName)
        scheduler = nil
        manager = nil
        defaults = nil
        super.tearDown()
    }

    private func makeScheduler() -> SleepScheduler {
        SleepScheduler(timerManager: manager, canUseApp: { [unowned self] in self.canUseApp })
    }

    private func enable() {
        let time = Calendar.current.dateComponents([.hour, .minute], from: bedtime)
        scheduler.save(SleepSchedule(isEnabled: true, nights: Set(1...7), hour: time.hour!, minute: time.minute!))
    }

    private func check(minutesBefore minutes: Double) {
        scheduler.check(now: bedtime.addingTimeInterval(-minutes * 60))
    }

    func testStartsTheCountdownInsideTheLead() {
        enable()
        check(minutesBefore: 31)
        XCTAssertFalse(manager.isActive)
        check(minutesBefore: 30)
        XCTAssertTrue(manager.isActive)
        XCTAssertEqual(manager.endDate, bedtime)
    }

    func testLongAlert_startsEarlier() {
        manager.setWarningThreshold(seconds: 45 * 60)
        enable()
        check(minutesBefore: 45)
        XCTAssertTrue(manager.isActive)
    }

    func testDisabled_neverStarts() {
        check(minutesBefore: 10)
        XCTAssertFalse(manager.isActive)
    }

    func testExpiredTrial_neverStarts() {
        canUseApp = false
        enable()
        check(minutesBefore: 10)
        XCTAssertFalse(manager.isActive)
    }

    func testTooLittleNotice_skipsTheNight() {
        enable()
        check(minutesBefore: 0.5)
        XCTAssertFalse(manager.isActive)
    }

    func testCancelledCountdown_staysCancelledAlsoAfterRelaunch() {
        enable()
        check(minutesBefore: 30)
        manager.cancelTimer()
        check(minutesBefore: 20)
        XCTAssertFalse(manager.isActive)

        scheduler = makeScheduler()
        check(minutesBefore: 10)
        XCTAssertFalse(manager.isActive)
    }

    func testRelaunchDuringCountdown_startsItAgain() {
        enable()
        check(minutesBefore: 30)
        XCTAssertTrue(manager.isActive)

        // A new manager on the same settings is what a relaunch gives.
        manager = SleepTimerManager(defaults: defaults)
        manager.sleepAction = { _ in XCTFail("The Mac must not sleep in these tests") }
        scheduler = makeScheduler()
        check(minutesBefore: 20)
        XCTAssertTrue(manager.isActive)
    }

    func testRelaunchAfterExtending_keepsTheExtraTime() {
        enable()
        check(minutesBefore: 30)
        manager.snoozeTimer(minutes: 60)
        let extendedEnd = manager.endDate

        manager = SleepTimerManager(defaults: defaults)
        manager.sleepAction = { _ in XCTFail("The Mac must not sleep in these tests") }
        scheduler = makeScheduler()
        XCTAssertEqual(manager.endDate, extendedEnd)

        // Cancelling it still ends the night, also after another relaunch.
        manager.cancelTimer()
        scheduler = makeScheduler()
        check(minutesBefore: 10)
        XCTAssertFalse(manager.isActive)
    }

    func testRunningTimer_isLeftAlone() {
        enable()
        manager.startTimer(minutes: 15)
        let end = manager.endDate
        check(minutesBefore: 20)
        XCTAssertEqual(manager.endDate, end)

        manager.cancelTimer()
        check(minutesBefore: 10)
        XCTAssertFalse(manager.isActive)
    }

    func testTimerThatEndedWhileAsleep_doesNotUseUpTheNight() {
        enable()
        manager.setWarningEnabled(false)
        manager.startTimer(seconds: 0.5)
        // The run loop stands still, as it does while the Mac sleeps, so no tick
        // clears the timer before the check.
        Thread.sleep(forTimeInterval: 0.6)
        check(minutesBefore: 20)
        XCTAssertNotEqual(manager.endDate, bedtime)

        manager.cancelTimer() // What the next tick does.
        check(minutesBefore: 19)
        XCTAssertEqual(manager.endDate, bedtime)
    }

    func testCancelledNight_isNoLongerTheNextBedtime() {
        enable()
        let now = bedtime.addingTimeInterval(-30 * 60)
        XCTAssertEqual(scheduler.upcomingBedtime(of: scheduler.schedule, after: now), bedtime)

        check(minutesBefore: 30)
        manager.cancelTimer()
        XCTAssertEqual(scheduler.upcomingBedtime(of: scheduler.schedule, after: now),
                       Calendar.current.date(byAdding: .day, value: 1, to: bedtime))
    }

    func testSchedule_isRestored() {
        enable()
        XCTAssertEqual(makeScheduler().schedule, scheduler.schedule)
    }
}
