import SwiftUI

/// Shared by the menu bar panel, pre-sleep alert and secondary windows.
struct SleepPalette {
    let scheme: ColorScheme

    var moon: Color {
        scheme == .dark ? Color(red: 1, green: 0.89, blue: 0.65) : Color(red: 0.62, green: 0.36, blue: 0.03)
    }

    var accent: Color {
        scheme == .dark ? Color(red: 0.73, green: 0.79, blue: 1) : Color(red: 0.23, green: 0.30, blue: 0.69)
    }

    var background: LinearGradient {
        let colors = scheme == .dark
            ? [Color(red: 0.11, green: 0.15, blue: 0.28), Color(red: 0.07, green: 0.09, blue: 0.19),
               Color(red: 0.18, green: 0.15, blue: 0.31)]
            : [Color(red: 0.95, green: 0.96, blue: 1), Color.white, Color(red: 0.94, green: 0.92, blue: 1)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct SleepButtonStyle: ButtonStyle {
    enum Kind { case timer, primary, cancel }
    var kind: Kind = .timer
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let palette = SleepPalette(scheme: scheme)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let tint = kind == .cancel ? Color.red : palette.accent
        let fill = kind == .primary ? palette.moon : tint.opacity(scheme == .dark ? 0.13 : 0.09)
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(kind == .primary ? Color(nsColor: .windowBackgroundColor) : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(tint.opacity(contrast == .increased ? 0.8 : 0.18)))
            .overlay(shape.fill(Color.primary.opacity(configuration.isPressed ? 0.12 : 0)))
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.5)
    }
}

struct TimerReadout: View {
    @EnvironmentObject private var timer: SleepTimerManager
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 6) {
            Text(timer.timeRemainingText)
                .font(.system(size: 46, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(SleepPalette(scheme: scheme).moon)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Label(timer.sleepMode == .system
                  ? "Mac sleeps at \(timer.targetTimeText)"
                  : "Display sleeps at \(timer.targetTimeText)",
                  systemImage: timer.sleepMode == .system ? "moon.stars" : "display")
                .foregroundStyle(.secondary)
        }
    }
}

struct PurchaseLink: View {
    var body: some View {
        Link("Buy · $4.20", destination: URL(string: "https://sleepbar.nateships.dev/purchase")!)
            .accessibilityLabel("Buy SleepBar for $4.20")
    }
}
