// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import Foundation
import PawpadCore

enum SystemTests {
    static func run(_ suite: TestSuite) {
        suite.expect(!TrickAction().isRunnable && TrickAction(kind: .mute).isRunnable,
                     "an action without a target runs as soon as it is chosen")
        for kind in TrickAction.Kind.allCases where kind.needsTarget {
            suite.expect(!TrickAction(kind: kind).isRunnable && !TrickAction(kind: kind, target: " \n").isRunnable
                         && TrickAction(kind: kind, target: "x").isRunnable,
                         "\(kind.rawValue) waits for its target")
        }

        func name(_ major: Int, _ minor: Int) -> String {
            PermissionName.current(OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0))
        }
        suite.expect(name(14, 0) == "Accessibility" && name(26, 7) == "Accessibility", "the name up to macOS 26")
        suite.expect(name(27, 0) == "Device Control and Data Access" && name(27, 2) == name(27, 0),
                     "the name on 27.0 to 27.2")
        suite.expect(name(27, 3) == "System & App Protection Override" && name(28, 0) == name(27, 3),
                     "the name from 27.3")

        suite.expect(DisabledTapRecovery(tapHeld: true, tapShouldRun: true) == .rearm
                     && DisabledTapRecovery(tapHeld: true, tapShouldRun: false) == .tearDown
                     && DisabledTapRecovery(tapHeld: false, tapShouldRun: true) == .leaveStopped,
                     "a tap stopped on purpose is never switched back on")
    }
}
