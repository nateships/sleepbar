//
//  TelemetryManager.swift
//  SleepBar
//

import AppKit
import CloudKit
import Foundation

/// The values that only some events have. Each one is a CloudKit field, so that the
/// CloudKit dashboard can filter on it. A new field must be in the production schema
/// before a release sends it, or CloudKit refuses the whole record.
struct TelemetryDetails: Codable, Equatable {
    var startedBy: String?
    var durationSeconds: Double?
    var secondsLeft: Double?
    var alertSeconds: Double?
    var snoozeMinutes: Int?
    var sleepMode: String?
    var reason: String?
}

struct TelemetryEvent: Codable, Equatable {
    /// Also the name of the CloudKit record, so that a second try cannot save the event twice.
    let id: UUID
    let type: String
    let timestamp: Date
    let anonymousId: String
    let appVersion: String
    let osVersion: String
    let licenseStatus: String
    let details: TelemetryDetails

    var record: CKRecord {
        let record = CKRecord(recordType: "TelemetryEvent", recordID: CKRecord.ID(recordName: id.uuidString))
        record["eventType"] = type
        record["timestamp"] = timestamp
        record["anonymousId"] = anonymousId
        record["appVersion"] = appVersion
        record["osVersion"] = osVersion
        record["licenseStatus"] = licenseStatus
        record["startedBy"] = details.startedBy
        record["durationSeconds"] = details.durationSeconds
        record["secondsLeft"] = details.secondsLeft
        record["alertSeconds"] = details.alertSeconds
        record["snoozeMinutes"] = details.snoozeMinutes
        record["sleepMode"] = details.sleepMode
        record["reason"] = details.reason
        return record
    }
}

final class TelemetryManager {
    static let shared = TelemetryManager()

    /// Without iCloud, events never leave the Mac. Keep only the newest ones.
    static let maxPendingEvents = 200

    // Created on first use. A build without the iCloud entitlement, or a user who
    // turned analytics off, must not touch CloudKit.
    private lazy var container = CKContainer(identifier: "iCloud.app.sleepbar.SleepBar")
    private let defaults: UserDefaults

    private let enabledKey = "telemetryEnabled"
    private let anonymousIdKey = "telemetryAnonymousId"
    private let pendingKey = "telemetryPendingEvents"
    private let lastActiveKey = "telemetryLastActiveDate"

    /// Sends events and returns the IDs of those that arrived. Tests replace it.
    var send: (([TelemetryEvent]) async -> Set<UUID>)?
    private var isSending = false

    /// Events that CloudKit does not have yet. Stored, because the Mac often goes
    /// to sleep or offline before an event arrives.
    private(set) var pending: [TelemetryEvent] {
        didSet { defaults.set(try? JSONEncoder().encode(pending), forKey: pendingKey) }
    }

    var isEnabled: Bool {
        get { defaults.object(forKey: enabledKey) == nil ? true : defaults.bool(forKey: enabledKey) }
        set {
            defaults.set(newValue, forKey: enabledKey)
            if !newValue { pending = [] }
        }
    }

    private var anonymousId: String {
        if let existing = defaults.string(forKey: anonymousIdKey) {
            return existing
        }
        let newId = UUID().uuidString
        defaults.set(newId, forKey: anonymousIdKey)
        return newId
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }

    private var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    private var licenseStatus: String {
        let lm = LicenseManager.shared
        if lm.isLicensed { return "licensed" }
        if lm.isTrialActive { return "trial" }
        return "expired"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pending = defaults.data(forKey: pendingKey)
            .flatMap { try? JSONDecoder().decode([TelemetryEvent].self, from: $0) } ?? []
    }

    /// Call this once, at launch.
    func start() {
        track("app_launch")
        refresh()

        // SleepBar can run for weeks, so a launch does not show who uses it today.
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    /// Tracks "active" once per calendar day, and tries again to send what is left.
    func refresh(now: Date = Date()) {
        let lastActive = defaults.object(forKey: lastActiveKey) as? Date
        if isEnabled, lastActive.map({ !Calendar.current.isDate($0, inSameDayAs: now) }) ?? true {
            defaults.set(now, forKey: lastActiveKey)
            track("active")
        } else {
            sendPending()
        }
    }

    func track(_ type: String, _ details: TelemetryDetails = TelemetryDetails()) {
        guard isEnabled else { return }

        let event = TelemetryEvent(
            id: UUID(), type: type, timestamp: Date(), anonymousId: anonymousId, appVersion: appVersion,
            osVersion: osVersion, licenseStatus: licenseStatus, details: details)
        pending = (pending + [event]).suffix(Self.maxPendingEvents)
        sendPending()
    }

    private func sendPending() {
        guard isEnabled, !isSending, !pending.isEmpty else { return }
        isSending = true
        let events = pending
        Task {
            let sent = await (send ?? saveToCloudKit)(events)
            isSending = false
            guard !sent.isEmpty else { return }
            pending.removeAll { sent.contains($0.id) }
            // More events can arrive during a send.
            sendPending()
        }
    }

    private func saveToCloudKit(_ events: [TelemetryEvent]) async -> Set<UUID> {
        // The default waits up to a week for a network, and no other send can start until then.
        let configuration = CKOperation.Configuration()
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60

        do {
            let results = try await container.publicCloudDatabase.configuredWith(configuration: configuration) {
                try await $0.modifyRecords(saving: events.map(\.record), deleting: [], atomically: false).saveResults
            }
            var sent: Set<UUID> = []
            for (recordID, result) in results {
                guard let id = UUID(uuidString: recordID.recordName) else { continue }
                switch result {
                case .success:
                    sent.insert(id)
                case .failure(let error as CKError) where error.code == .serverRecordChanged:
                    // An earlier try saved it, but the answer got lost.
                    sent.insert(id)
                case .failure(let error):
                    log("Failed to save an event: \(error)")
                }
            }
            log("Saved \(sent.count) of \(events.count) events")
            return sent
        } catch {
            log("Failed to send \(events.count) events: \(error)")
            return []
        }
    }

    private func log(_ message: String) {
        #if DEBUG
        print("[Telemetry] \(message)")
        #endif
    }
}
