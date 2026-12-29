import XCTest
@testable import SleepBar

/// Covers what the Siri and Shortcuts actions do to the timer. The actions
/// themselves use the shared timer of the app, so the tests do not run them.
@MainActor
final class SleepIntentsTests: XCTestCase {

    private var defaults: UserDefaults!
    private var manager: SleepTimerManager!
    private let suiteName = "SleepIntentsTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        manager = SleepTimerManager(defaults: defaults)
        manager.sleepAction = { _ in XCTFail("The Mac must not sleep in these tests") }
    }

    override func tearDown() {
        manager.cancelTimer()
        defaults.removePersistentDomain(forName: suiteName)
        manager = nil
        defaults = nil
        super.tearDown()
    }

    func testStart_startsAndReplacesTheTimer() throws {
        try manager.startFromShortcut(minutes: 30, canUseApp: true)
        XCTAssertEqual(manager.minutesLeft, 30)
        try manager.startFromShortcut(minutes: 45, canUseApp: true)
        XCTAssertEqual(manager.minutesLeft, 45)
    }

    func testStart_withExpiredTrial_throws() {
        XCTAssertThrowsError(try manager.startFromShortcut(minutes: 30, canUseApp: false)) {
            XCTAssertEqual($0 as? SleepIntentError, .locked)
        }
        XCTAssertFalse(manager.isActive)
    }

    func testStart_notLongerThanTheAlert_throwsAndKeepsTheRunningTimer() throws {
        manager.setWarningThreshold(seconds: 600)
        try manager.startFromShortcut(minutes: 30, canUseApp: true)
        let end = manager.endDate

        XCTAssertThrowsError(try manager.startFromShortcut(minutes: 10, canUseApp: true)) {
            XCTAssertEqual($0 as? SleepIntentError, .alertTooLong(minutes: 10))
        }
        XCTAssertEqual(manager.endDate, end)
        XCTAssertFalse(manager.isAlertTimeInvalid)

        manager.setWarningEnabled(false)
        try manager.startFromShortcut(minutes: 10, canUseApp: true)
        XCTAssertEqual(manager.minutesLeft, 10)
    }

    func testMinutesLeft_roundsUpAndIsZeroWithoutATimer() {
        XCTAssertEqual(manager.minutesLeft, 0)
        manager.setWarningEnabled(false)
        manager.startTimer(seconds: 20)
        XCTAssertEqual(manager.minutesLeft, 1)
    }
}
