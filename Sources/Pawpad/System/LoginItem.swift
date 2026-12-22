// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import Foundation
import ServiceManagement

/// Opening Pawpad at login, through the system's own list of login items.
final class LoginItem: ObservableObject {
    static let shared = LoginItem()

    @Published private(set) var isOn = SMAppService.mainApp.status == .enabled
    /// macOS keeps it off until it is allowed in System Settings.
    @Published private(set) var needsApproval = SMAppService.mainApp.status == .requiresApproval
    @Published private(set) var problem: String?

    private init() {}

    func refresh() {
        let status = SMAppService.mainApp.status
        isOn = status == .enabled
        needsApproval = status == .requiresApproval
    }

    func set(_ on: Bool) {
        problem = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            // Waiting for approval is reported as an error too, and has its own note.
            if SMAppService.mainApp.status != .requiresApproval { problem = error.localizedDescription }
        }
        refresh()
    }

    func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
