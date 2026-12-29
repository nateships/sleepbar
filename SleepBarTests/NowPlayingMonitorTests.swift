//
//  NowPlayingMonitorTests.swift
//  SleepBarTests
//

import XCTest
import MediaRemoteAdapter
@testable import SleepBar

final class NowPlayingMonitorTests: XCTestCase {

    private func info(isPlaying: Bool? = true,
                      durationSeconds: Double? = 600,
                      elapsedSeconds: Double = 100,
                      reportedSecondsAgo: Double = 0,
                      playbackRate: Double? = 1,
                      title: String? = "Film") -> TrackInfo {
        let payload = TrackInfo.Payload(
            title: title,
            isPlaying: isPlaying,
            durationMicros: durationSeconds.map { $0 * 1_000_000 },
            elapsedTimeMicros: elapsedSeconds * 1_000_000,
            applicationName: "Player",
            timestampEpochMicros: (Date().timeIntervalSince1970 - reportedSecondsAgo) * 1_000_000,
            playbackRate: playbackRate
        )
        return TrackInfo(payload: payload)
    }

    func testPlayingItem_endsAtDurationMinusElapsed() {
        let item = NowPlayingMonitor.item(from: info())
        XCTAssertNotNil(item)
        XCTAssertEqual(item?.title, "Film")
        XCTAssertEqual(item?.appName, "Player")
        XCTAssertEqual(item!.endDate.timeIntervalSinceNow, 500, accuracy: 2)
    }

    func testDoubleSpeed_endsInHalfTheTime() {
        // At 2x, 60 seconds move the position from 100 to 220. The other 380 take 190.
        let item = NowPlayingMonitor.item(from: info(reportedSecondsAgo: 60, playbackRate: 2))
        XCTAssertEqual(item!.endDate.timeIntervalSinceNow, 190, accuracy: 2)
    }

    func testMissingPlaybackRate_countsAsNormalSpeed() {
        let item = NowPlayingMonitor.item(from: info(reportedSecondsAgo: 60, playbackRate: nil))
        XCTAssertEqual(item!.endDate.timeIntervalSinceNow, 440, accuracy: 2)
    }

    func testNilInfo_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: nil))
    }

    func testPausedItem_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: info(isPlaying: false)))
    }

    func testMissingDuration_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: info(durationSeconds: nil)))
    }

    func testInfiniteDuration_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: info(durationSeconds: .infinity)))
    }

    func testEndsWithinAMinute_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: info(durationSeconds: 600, elapsedSeconds: 570)))
    }

    func testEmptyTitle_returnsNil() {
        XCTAssertNil(NowPlayingMonitor.item(from: info(title: "")))
    }
}
