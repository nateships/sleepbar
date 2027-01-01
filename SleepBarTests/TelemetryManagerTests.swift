import XCTest
@testable import SleepBar

@MainActor
final class TelemetryManagerTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suiteName = "TelemetryManagerTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    /// Each send fulfills `sent`. Without a network, no event arrives.
    private func makeManager(online: Bool, sent: XCTestExpectation? = nil) -> TelemetryManager {
        let manager = TelemetryManager(defaults: defaults)
        manager.send = { events in
            sent?.fulfill()
            return online ? Set(events.map(\.id)) : []
        }
        return manager
    }

    private func waitUntilSent(_ manager: TelemetryManager) async {
        for _ in 0..<200 where !manager.pending.isEmpty {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(manager.pending.isEmpty)
    }

    func testTrack_online_sendsTheEvent() async {
        let manager = makeManager(online: true)
        manager.track("timer_start")
        await waitUntilSent(manager)
    }

    func testTrack_offline_sendsTheEventAfterARelaunch() async {
        let failed = expectation(description: "send failed")
        let offline = makeManager(online: false, sent: failed)
        offline.track("timer_complete", TelemetryDetails(sleepMode: "System"))
        await fulfillment(of: [failed], timeout: 2)

        let relaunched = makeManager(online: true)
        XCTAssertEqual(relaunched.pending, offline.pending)
        XCTAssertEqual(relaunched.pending.first?.details.sleepMode, "System")
        relaunched.refresh()
        await waitUntilSent(relaunched)
    }

    func testTrack_offline_keepsOnlyTheNewestEvents() {
        let manager = makeManager(online: false)
        for index in 0...TelemetryManager.maxPendingEvents { manager.track("event_\(index)") }
        XCTAssertEqual(manager.pending.count, TelemetryManager.maxPendingEvents)
        XCTAssertEqual(manager.pending.first?.type, "event_1")
    }

    func testDisabled_deletesPendingEventsAndTracksNothing() {
        let manager = makeManager(online: false)
        manager.track("timer_start")
        manager.isEnabled = false
        XCTAssertTrue(manager.pending.isEmpty)

        manager.track("timer_start")
        manager.refresh()
        XCTAssertTrue(manager.pending.isEmpty)
    }

    func testRefresh_tracksActiveOncePerDay() {
        let manager = makeManager(online: false)
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        manager.refresh(now: noon)
        manager.refresh(now: noon.addingTimeInterval(3600))
        XCTAssertEqual(manager.pending.map(\.type), ["active"])

        manager.refresh(now: noon.addingTimeInterval(86400))
        XCTAssertEqual(manager.pending.map(\.type), ["active", "active"])
    }

    func testRecord_hasAFieldForEachDetail() {
        let manager = makeManager(online: false)
        manager.track("timer_start", TelemetryDetails(
            startedBy: TimerStart.schedule.rawValue, durationSeconds: 1800, sleepMode: "System"))
        let event = manager.pending[0]
        let record = event.record
        XCTAssertEqual(record.recordID.recordName, event.id.uuidString)
        XCTAssertEqual(record["eventType"] as? String, "timer_start")
        XCTAssertEqual(record["startedBy"] as? String, "schedule")
        XCTAssertEqual(record["durationSeconds"] as? Double, 1800)
        XCTAssertNil(record["reason"])
    }
}
