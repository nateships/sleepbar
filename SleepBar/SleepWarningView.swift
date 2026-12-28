//
//  SleepWarningView.swift
//  SleepBar
//

import SwiftUI

struct SleepWarningView: View {
    @Environment(\.colorScheme) private var scheme
    let onCancel: () -> Void
    let onSnooze: (Int) -> Void
    let onSleepNow: () -> Void

    var body: some View {
        let palette = SleepPalette(scheme: scheme)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(spacing: 16) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 34))
                .foregroundStyle(palette.moon)
                .accessibilityHidden(true)
            Text("Time to wind down")
                .font(.title2.weight(.semibold))

            TimerReadout()
            Divider()

            HStack(spacing: 8) {
                ForEach([5, 10, 30], id: \.self) { minutes in
                    Button("+\(minutes) min") { onSnooze(minutes) }
                        .accessibilityLabel("Snooze for \(minutes) minutes")
                }
            }
            .buttonStyle(SleepButtonStyle())

            Button("Sleep Now", systemImage: "moon.zzz.fill", action: onSleepNow)
                .buttonStyle(SleepButtonStyle(kind: .primary))
            Button("Cancel Timer", systemImage: "xmark.circle", action: onCancel)
                .buttonStyle(SleepButtonStyle(kind: .cancel))
        }
        .padding(24)
        .frame(width: 340)
        .background(palette.background, in: shape)
        .overlay(shape.strokeBorder(palette.accent.opacity(0.3)))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    SleepWarningView(onCancel: {}, onSnooze: { _ in }, onSleepNow: {})
        .environmentObject(SleepTimerManager())
}
