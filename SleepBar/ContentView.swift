//
//  ContentView.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import SwiftUI
import AppKit

/// Keeps the digits, and limits the number to `max`. Digits of other scripts
/// become ASCII, because Int() reads only those.
func filterNumeric(_ value: String, max: Int) -> String {
    let digits = value.compactMap(\.wholeNumberValue).filter { $0 < 10 }.map(String.init).joined()
    guard !digits.isEmpty else { return "" }
    // Int() returns nil for a number that is too long.
    guard let number = Int(digits), number <= max else { return String(max) }
    return digits
}

func filterHour(_ value: String) -> String {
    guard let hour = Int(filterNumeric(value, max: 12)), hour > 0 else { return "" }
    return String(hour)
}

func filterMinute(_ value: String) -> String {
    filterNumeric(value, max: 59)
}

struct ContentView: View {
    @EnvironmentObject var timerManager: SleepTimerManager
    @ObservedObject private var licenseManager = LicenseManager.shared
    @ObservedObject private var updateNotice = UpdateNotice.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSleepMode: SleepMode = .system
    // Custom timer inputs. AppStorage keeps edits when the menu closes
    // or the app relaunches, not only when a timer starts.
    // The section opens on appear when a custom timer was the last timer started.
    @AppStorage("showCustomInput") private var customTimerWasLastUsed = false
    @State private var showCustomInput = false
    @AppStorage("lastCustomMode") private var customMode: CustomTimerMode = .duration

    // Custom duration inputs
    @AppStorage("lastHours") private var hoursText: String = "0"
    @AppStorage("lastMinutes") private var minutesText: String = "15"

    // Specific time inputs
    @AppStorage("lastHour") private var hourText: String = "10"
    @AppStorage("lastMinute") private var minuteText: String = "00"
    @AppStorage("lastIsPM") private var isPM: Bool = true

    // Alert time input
    @State private var alertMinutesText: String = "1"
    @FocusState private var editingAlert: Bool
    private var alertMinutes: Int { Int(timerManager.warningThreshold / 60) }

    // Mirrors SMAppService status. onAppear reads it because the user can
    // change it in System Settings. The read is an XPC call, so it is not
    // in the initializer, which runs on every view update.
    @State private var launchAtLogin = false

    // Force refresh of target times when menu opens
    @State private var refreshID = UUID()

    // Current Now Playing item. Queried each time the menu opens.
    @StateObject private var nowPlaying = NowPlayingMonitor()

    enum CustomTimerMode: String, CaseIterable {
        case duration = "Duration"
        case specificTime = "Specific Time"
    }

    let quickTimers = [
        (minutes: 15, label: "15m"),
        (minutes: 30, label: "30m"),
        (minutes: 60, label: "1h"),
        (minutes: 120, label: "2h")
    ]

    @Environment(\.colorScheme) private var scheme
    private var palette: SleepPalette { SleepPalette(scheme: scheme) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 9) {
                Image(systemName: "moon.stars.fill")
                    .foregroundStyle(palette.moon)
                    .font(.title2)
                Text("SleepBar")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                appMenu
            }
            if let version = updateNotice.availableVersion {
                updateRow(version)
            }
            Divider()
            if timerManager.isActive {
                activeTimerView
            } else {
                timerSelectionView
            }
        }
        .padding(18)
        .frame(width: 344)
        .background(palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onAppear {
            selectedSleepMode = timerManager.sleepMode
            alertMinutesText = String(alertMinutes)
            launchAtLogin = LaunchAtLogin.isEnabled
            showCustomInput = customTimerWasLastUsed
            restoreEmptyCustomInputs()
            refreshID = UUID()
            nowPlaying.refresh()
        }
    }

    private func updateRow(_ version: String) -> some View {
        Button {
            dismiss()
            SparkleHelper.shared.checkForUpdates()
        } label: {
            HStack {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(palette.accent)
                Text("Update available")
                Spacer()
                Text(version)
                    .fontWeight(.regular)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
        }
        .buttonStyle(SleepButtonStyle())
    }

    private var appMenu: some View {
        Menu {
            Toggle("Open at Login", isOn: openAtLogin)
            Button("Check for Updates…") {
                SparkleHelper.shared.checkForUpdates()
            }
            if !licenseManager.isLicensed {
                Button("Activate License…") { showWindow("license") }
            }
            Button("About SleepBar") { showWindow("about") }
            #if DEBUG
            Button("Developer Tools") { showWindow("devtools") }
            #endif
            Divider()
            Button("Quit SleepBar") { NSApplication.shared.terminate(nil) }
        } label: {
            Label("SleepBar Settings", systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
                .font(.title3)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Settings, updates and more")
    }

    private var openAtLogin: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { enabled in
                do {
                    try LaunchAtLogin.setEnabled(enabled)
                } catch {
                    NSLog("Launch at login change failed: \(error.localizedDescription)")
                }
                launchAtLogin = LaunchAtLogin.isEnabled
            }
        )
    }

    private func showWindow(_ id: String) {
        dismiss()
        openWindow(id: id)
    }

    private var activeTimerView: some View {
        VStack(spacing: 16) {
            TimerReadout()
                .padding(.vertical, 16)
            VStack(alignment: .leading, spacing: 8) {
                Text("Extend Timer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach([5, 10, 30, 60], id: \.self) { minutes in
                        Button(minutes == 60 ? "+1h" : "+\(minutes)m") {
                            timerManager.snoozeTimer(minutes: minutes)
                        }
                        .accessibilityLabel("Extend by \(minutes) minutes")
                    }
                }
                .buttonStyle(SleepButtonStyle())
            }
            Button("Cancel Timer", systemImage: "xmark.circle") {
                timerManager.cancelTimer()
            }
            .buttonStyle(SleepButtonStyle(kind: .cancel))
        }
    }

    private var timerSelectionView: some View {
        VStack(spacing: 13) {
            if !showCustomInput {
                quickTimerOptions
            }
            Button {
                showCustomInput.toggle()
                restoreEmptyCustomInputs()
            } label: {
                HStack {
                    Image(systemName: showCustomInput ? "chevron.left" : "chevron.right")
                        .font(.caption)
                    Text(showCustomInput ? "Quick Timers" : "Custom Timer")
                    Spacer()
                }
                .fontWeight(.medium)
                .frame(height: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showCustomInput {
                customTimerSection
            }
            Divider()
            ScheduleSection(openAtLogin: openAtLogin) { showWindow("license") }
            Divider()
            HStack {
                Text("Sleep Mode").fontWeight(.medium)
                Spacer()
                Picker("Sleep Mode", selection: $selectedSleepMode) {
                    ForEach(SleepMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.regular)
                .onChange(of: selectedSleepMode) { _, newValue in
                    timerManager.setSleepMode(newValue)
                }
            }
            Divider()
            alertSettings
            if !licenseManager.isLicensed {
                trialBanner
            }
        }
    }

    private var quickTimerOptions: some View {
        VStack(spacing: 9) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible())], spacing: 9) {
                ForEach(quickTimers, id: \.minutes) { option in
                    Button {
                        guard licenseManager.canUseApp else { return showWindow("license") }
                        customTimerWasLastUsed = false
                        timerManager.startTimer(minutes: option.minutes)
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: licenseManager.canUseApp ? "clock" : "lock.fill")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(palette.accent)
                            Text(option.label)
                                .font(.system(size: 17, weight: .semibold))
                            if licenseManager.canUseApp {
                                Text(targetTimeForMinutes(option.minutes))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(height: 77)
                    }
                    .accessibilityLabel("Sleep in \(option.minutes) minutes")
                    .accessibilityValue(licenseManager.canUseApp ? targetTimeForMinutes(option.minutes) : "Locked")
                }
            }
            .id(refreshID)

            if let item = nowPlaying.item {
                Button {
                    guard licenseManager.canUseApp else { return showWindow("license") }
                    customTimerWasLastUsed = false
                    timerManager.startTimer(until: item.endDate, startedBy: .media)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: licenseManager.canUseApp ? "waveform" : "lock.fill")
                            .font(.title2)
                            .foregroundStyle(palette.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("When media ends")
                            Text([item.title, item.appName].compactMap { $0 }.joined(separator: " · "))
                                .font(.caption)
                                .fontWeight(.regular)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if licenseManager.canUseApp {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(compactDuration(item.endDate.timeIntervalSinceNow))
                                Text(SleepTimerManager.timeText(item.endDate))
                                    .font(.caption)
                                    .fontWeight(.regular)
                                    .foregroundStyle(.secondary)
                            }
                            .fixedSize()
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 54)
                }
            }
        }
        .buttonStyle(SleepButtonStyle())
    }

    private var alertSettings: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Pre-Sleep Alert").fontWeight(.medium)
                Spacer()
                Toggle("Pre-Sleep Alert", isOn: Binding(
                    get: { timerManager.warningEnabled },
                    set: { timerManager.setWarningEnabled($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            if timerManager.warningEnabled {
                HStack(spacing: 6) {
                    TextField("1", text: $alertMinutesText)
                        .accessibilityLabel("Minutes before sleep")
                        .multilineTextAlignment(.center)
                        .frame(width: 40)
                        .onChange(of: alertMinutesText) { _, newValue in
                            let filtered = filterNumeric(newValue, max: 60)
                            alertMinutesText = filtered
                            if let minutes = Int(filtered), minutes > 0 {
                                timerManager.setWarningThreshold(seconds: TimeInterval(minutes * 60))
                                timerManager.isAlertTimeInvalid = false
                            }
                        }
                        .focused($editingAlert)
                        .onSubmit { editingAlert = false }
                        .onChange(of: editingAlert) { _, editing in
                            if !editing { alertMinutesText = String(alertMinutes) }
                        }
                    Stepper("Alert minutes", value: Binding(
                        get: { alertMinutes },
                        set: { alertMinutesText = String($0) }
                    ), in: 1...60)
                    .labelsHidden()
                    Text(alertMinutes == 1 ? "minute before sleep" : "minutes before sleep")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if timerManager.isAlertTimeInvalid {
                    Label("Set the alert shorter than the timer.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var trialBanner: some View {
        HStack {
            if licenseManager.isTrialActive {
                let days = licenseManager.daysRemainingInTrial
                Text(days == 1 ? "1 day left in trial" : "\(days) days left in trial")
            } else {
                Text("Trial expired")
            }
            Spacer()
            Button("Activate") { showWindow("license") }
            PurchaseLink()
                .foregroundStyle(palette.accent)
                .fontWeight(.semibold)
        }
        .font(.caption)
        .controlSize(.small)
        .padding(10)
        .background(palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var customTimerSection: some View {
        VStack(spacing: 12) {
            // Mode Selector
            Picker("Timer type", selection: $customMode) {
                ForEach(CustomTimerMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)

            Divider()

            // Input Fields based on mode
            if customMode == .duration {
                durationInputFields
            } else {
                specificTimeInputFields
            }

            // Single Start Button
            Button(action: startCustomTimer) {
                HStack {
                    Image(systemName: "play.fill")
                        .font(.caption)
                    Text("Start Timer")
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(SleepButtonStyle(kind: .primary))
            .controlSize(.regular)
            .disabled(!isCustomTimerValid)
        }
        .padding(16)
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .id(refreshID) // Force refresh when refreshID changes
    }

    private var durationInputFields: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(spacing: 4) {
                    TextField("0", text: $hoursText)
                        .accessibilityLabel("Hours")
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .frame(width: 70, height: 50)
                        .background(palette.accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .onChange(of: hoursText) { _, newValue in
                            hoursText = filterNumeric(newValue, max: 23)
                        }
                    Text("hours")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(":")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.secondary)

                VStack(spacing: 4) {
                    TextField("15", text: $minutesText)
                        .accessibilityLabel("Minutes")
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .frame(width: 70, height: 50)
                        .background(palette.accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .onChange(of: minutesText) { _, newValue in
                            minutesText = filterNumeric(newValue, max: 59)
                        }
                    Text("minutes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            // Target time display
            if isCustomTimerValid {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text("Sleep at \(targetTimeForCustomDuration())")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
    }

    private var specificTimeInputFields: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                TextField("10", text: $hourText)
                    .accessibilityLabel("Hour")
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .frame(width: 70, height: 60)
                    .background(palette.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onChange(of: hourText) { _, newValue in
                        hourText = filterHour(newValue)
                    }

                Text(":")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.secondary)

                TextField("00", text: $minuteText)
                    .accessibilityLabel("Minute")
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .frame(width: 70, height: 60)
                    .background(palette.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onChange(of: minuteText) { _, newValue in
                        minuteText = filterMinute(newValue)
                    }

                Picker("Time of day", selection: $isPM) {
                    Text("AM").tag(false)
                    Text("PM").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 84)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 8)
    }

    private var isCustomTimerValid: Bool {
        if customMode == .duration {
            let h = Int(hoursText) ?? 0
            let m = Int(minutesText) ?? 0
            return h > 0 || m > 0
        } else {
            guard let hour = Int(hourText), let minute = Int(minuteText) else { return false }
            return hour >= 1 && hour <= 12 && minute >= 0 && minute <= 59
        }
    }

    private func startCustomTimer() {
        guard licenseManager.canUseApp else {
            showWindow("license")
            return
        }

        customTimerWasLastUsed = true

        if customMode == .duration {
            let hours = Int(hoursText) ?? 0
            let minutes = Int(minutesText) ?? 0
            let totalSeconds = TimeInterval(hours * 3600 + minutes * 60)
            if totalSeconds > 0 {
                timerManager.startTimer(seconds: totalSeconds)
            }
        } else {
            startTimeBasedTimer()
        }
    }

    private func filterNumeric(_ value: String, max: Int) -> String {
        SleepBar.filterNumeric(value, max: max)
    }

    private func filterHour(_ value: String) -> String {
        SleepBar.filterHour(value)
    }

    private func filterMinute(_ value: String) -> String {
        SleepBar.filterMinute(value)
    }

    private func startTimeBasedTimer() {
        guard let hour = Int(hourText), let minute = Int(minuteText),
              let targetDate = sleepTargetDate(hour12: hour, minute: minute, isPM: isPM) else { return }
        timerManager.startTimer(until: targetDate)
    }

    private func targetTimeForMinutes(_ minutes: Int) -> String {
        let targetDate = Date().addingTimeInterval(TimeInterval(minutes * 60))
        return SleepTimerManager.timeText(targetDate)
    }

    /// "48m" or "1h 12m". Used for the Now Playing row.
    private func compactDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded()) / 60
        let hours = total / 60
        let minutes = total % 60
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        return "\(max(minutes, 1))m"
    }

    private func targetTimeForCustomDuration() -> String {
        let hours = Int(hoursText) ?? 0
        let minutes = Int(minutesText) ?? 0
        let totalSeconds = TimeInterval(hours * 3600 + minutes * 60)
        let targetDate = Date().addingTimeInterval(totalSeconds)
        return SleepTimerManager.timeText(targetDate)
    }

    // An empty field shows only its placeholder, but the Start button
    // stays disabled. Restore the defaults so the two do not disagree.
    private func restoreEmptyCustomInputs() {
        if hoursText.isEmpty && minutesText.isEmpty {
            hoursText = "0"
            minutesText = "15"
        }
        if hourText.isEmpty { hourText = "10" }
        if minuteText.isEmpty { minuteText = "00" }
    }
}

#Preview {
    ContentView()
        .environmentObject(SleepTimerManager.shared)
        .environmentObject(SleepScheduler.shared)
}
