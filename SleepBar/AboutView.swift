//
//  AboutView.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import SwiftUI
import AppKit

struct AboutView: View {
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var licenseManager = LicenseManager.shared
    @Environment(\.openWindow) private var openWindow
    @State private var telemetryEnabled: Bool = TelemetryManager.shared.isEnabled
    @State private var isDeactivating = false
    @State private var deactivationFailed = false

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    var body: some View {
        let palette = SleepPalette(scheme: scheme)
        VStack(spacing: 20) {
            // Icon
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 46))
                .foregroundStyle(palette.moon)
                .padding(.top, 20)

            // App Name
            Text("SleepBar")
                .font(.system(size: 28, weight: .bold))

            // Version
            Text("Version \(appVersion)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()
                .padding(.horizontal, 30)

            // Description
            Text("A sleep timer for your Mac")
                .foregroundStyle(.secondary)

            // Website Link
            Link(destination: URL(string: "https://sleepbar.nateships.dev")!) {
                HStack(spacing: 4) {
                    Image(systemName: "link")
                        .font(.caption)
                    Text("sleepbar.nateships.dev")
                        .font(.body)
                }
                .foregroundStyle(palette.accent)
            }
            .buttonStyle(.plain)

            // License Status
            VStack(spacing: 10) {
                if licenseManager.isLicensed {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Licensed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let email = licenseManager.customerEmail {
                        Text(email)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Button(action: {
                        isDeactivating = true
                        deactivationFailed = false
                        Task {
                            deactivationFailed = !(await licenseManager.deactivateLicense())
                            isDeactivating = false
                        }
                    }) {
                        if isDeactivating {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text("Deactivate License")
                                .font(.caption)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isDeactivating)
                    if deactivationFailed {
                        Text("Could not deactivate this Mac. Check your connection, then try again.")
                            .font(.caption2)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 30)
                    }
                } else if licenseManager.isTrialActive {
                    HStack(spacing: 4) {
                        Image(systemName: "clock.fill")
                            .foregroundStyle(palette.accent)
                        let days = licenseManager.daysRemainingInTrial
                        Text(days == 1 ? "Trial: 1 day left" : "Trial: \(days) days left")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Button("Activate License") {
                            openWindow(id: "license")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        PurchaseLink()
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Text("Trial Expired")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Button("Activate License") {
                            openWindow(id: "license")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        PurchaseLink()
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            Divider()
                .padding(.horizontal, 30)

            VStack(spacing: 8) {
                HStack {
                    Text("Share Analytics")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Toggle("Share Analytics", isOn: $telemetryEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .onChange(of: telemetryEnabled) { _, newValue in
                            TelemetryManager.shared.isEnabled = newValue
                        }
                }

                Text("Anonymous usage data sent via Apple's iCloud (CloudKit). No personal information is collected or linked to your identity.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 30)

            // Copyright
            Text("© 2026 Nate O'Farrell")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.bottom, 16)
        }
        .frame(width: 360)
        .background(palette.background)
        .onAppear {
            activateWindow()
        }
    }

    private func activateWindow() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let window = NSApplication.shared.windows.first(where: { $0.title == "About SleepBar" }) {
                window.level = .floating
                window.makeKeyAndOrderFront(nil)
            }
        }
    }
}

#Preview {
    AboutView()
}
