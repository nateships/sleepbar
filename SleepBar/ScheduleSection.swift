//
//  ScheduleSection.swift
//  SleepBar
//

import SwiftUI

/// The bedtime schedule row of the menu, and its editor.
struct ScheduleSection: View {
    @EnvironmentObject private var scheduler: SleepScheduler
    @ObservedObject private var licenseManager = LicenseManager.shared
    @Binding var openAtLogin: Bool
    let showLicense: () -> Void

    @State private var isEditing = false
    // Edits apply on Save. A half-typed time must not start a countdown.
    @State private var draft = SleepSchedule()

    var body: some View {
        VStack(spacing: 12) {
            Button {
                draft = scheduler.schedule
                isEditing.toggle()
            } label: {
                HStack {
                    Image(systemName: isEditing ? "chevron.down" : "chevron.right")
                        .font(.caption)
                    Text("Bedtime Schedule")
                    Spacer()
                    Text(status)
                        .font(.caption)
                        .fontWeight(.regular)
                        .foregroundStyle(.secondary)
                }
                .fontWeight(.medium)
                .frame(height: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isEditing {
                editor
            }
        }
    }

    private var status: String {
        guard scheduler.schedule.isEnabled else { return "Off" }
        // Without a license or a trial the schedule does not run. Do not promise a bedtime.
        return licenseManager.canUseApp ? nextBedtimeText(scheduler.schedule) : "Locked"
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            nightPicker
            DatePicker("Bedtime", selection: bedtime, displayedComponents: .hourAndMinute)
            Text(draft.nights.isEmpty
                 ? "Choose at least one night."
                 : "Next: \(nextBedtimeText(draft)). The countdown starts \(Int(scheduler.lead / 60)) minutes before.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !openAtLogin {
                Toggle("Open at Login", isOn: $openAtLogin)
                    .toggleStyle(.checkbox)
                Text("The schedule works only while SleepBar is running.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                if scheduler.schedule.isEnabled {
                    Button("Turn Off") {
                        var schedule = scheduler.schedule
                        schedule.isEnabled = false
                        close(saving: schedule)
                    }
                    .buttonStyle(SleepButtonStyle(kind: .cancel))
                }
                Button(scheduler.schedule.isEnabled ? "Save" : "Turn On") {
                    guard licenseManager.canUseApp else { return showLicense() }
                    draft.isEnabled = true
                    close(saving: draft)
                }
                .buttonStyle(SleepButtonStyle(kind: .primary))
                .disabled(draft.nights.isEmpty)
            }
        }
        .padding(16)
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var nightPicker: some View {
        let calendar = Calendar.current
        return HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { index in
                let night = (calendar.firstWeekday - 1 + index) % 7 + 1
                let isOn = draft.nights.contains(night)
                Button(calendar.veryShortStandaloneWeekdaySymbols[night - 1]) {
                    if isOn {
                        draft.nights.remove(night)
                    } else {
                        draft.nights.insert(night)
                    }
                }
                .buttonStyle(SleepButtonStyle(kind: isOn ? .primary : .timer))
                .accessibilityLabel(calendar.standaloneWeekdaySymbols[night - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // The picker needs a Date. Use a fixed day, so that a clock change today
    // cannot make a time impossible to pick.
    private var bedtime: Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: {
                calendar.date(from: DateComponents(year: 2026, month: 1, day: 1,
                                                   hour: draft.hour, minute: draft.minute)) ?? Date()
            },
            set: { date in
                draft.hour = calendar.component(.hour, from: date)
                draft.minute = calendar.component(.minute, from: date)
            }
        )
    }

    private func close(saving schedule: SleepSchedule) {
        isEditing = false
        scheduler.save(schedule)
    }

    /// For example "Mon 11:00 PM". Shows which day an early morning bedtime falls on.
    private func nextBedtimeText(_ schedule: SleepSchedule) -> String {
        guard let next = scheduler.upcomingBedtime(of: schedule) else { return "" }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).hour().minute()
        // A week ahead, the weekday alone would read as today.
        let isNextWeek = next.timeIntervalSinceNow > 6 * 86_400
        return next.formatted(isNextWeek ? style.month(.abbreviated).day() : style)
    }
}
