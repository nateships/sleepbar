//
//  LaunchAtLogin.swift
//  SleepBar
//

import ServiceManagement

/// Registers SleepBar as a login item through SMAppService.
/// The user can also change this in System Settings > General > Login Items.
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            // macOS can hold the item until the user approves it in
            // System Settings. Take the user there, or the switch only
            // snaps back with no explanation. register() can also throw
            // in that state, so check the status before the error.
            let result = Result { try SMAppService.mainApp.register() }
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            } else {
                try result.get()
            }
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
