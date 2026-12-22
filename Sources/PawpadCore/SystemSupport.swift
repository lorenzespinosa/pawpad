// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// What a tap's callback owes a tap that was just reported as disabled.
package enum DisabledTapRecovery: Equatable {
    /// The system switched it off and it is still wanted: switch it back on.
    case rearm
    /// It may no longer run: tear it down, then sync from preferences.
    case tearDown
    /// Its owner already let go of it. Nothing to recover.
    case leaveStopped

    /// Switching a tap off is reported to its callback like any other disable,
    /// so the notice alone does not say the system took the tap away. An owner
    /// that no longer holds the port stopped it on purpose.
    package init(tapHeld: Bool, tapShouldRun: Bool) {
        self = !tapHeld ? .leaveStopped : tapShouldRun ? .rearm : .tearDown
    }
}

/// The permission that lets an app act on clicks and scrolls has had three
/// names. The texts use the one on this Mac.
package enum PermissionName {
    package static func current(_ version: OperatingSystemVersion) -> String {
        if version.majorVersion < 27 { return "Accessibility" }
        if version.majorVersion == 27, version.minorVersion < 3 { return "Device Control and Data Access" }
        return "System & App Protection Override"
    }
}
