//
//  MenuBarLabel.swift
//  SleepBar
//
//  Created by Nate O'Farrell on 10/31/25.
//

import SwiftUI

struct MenuBarLabel: View {
    @EnvironmentObject var timerManager: SleepTimerManager
    @ObservedObject private var updateNotice = UpdateNotice.shared

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: timerManager.isActive ? "moon.zzz.fill" : "moon.zzz")
                .symbolRenderingMode(.hierarchical)

            if updateNotice.availableVersion != nil {
                Text("•")
                    .accessibilityLabel("Update available")
            }

            if timerManager.isActive {
                Text(timerManager.timeRemainingText)
                    .monospacedDigit()
                    .font(.system(size: 12))
                Text("•")
                    .font(.system(size: 10))
                Text(timerManager.targetTimeText)
                    .font(.system(size: 12))
            }
        }
    }
}

#Preview {
    MenuBarLabel()
        .environmentObject(SleepTimerManager())
}
