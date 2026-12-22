// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// Turns millimetres of travel into the level's own stops.
package struct TrackpadLevelDial: Equatable {
    /// Travel that crosses the whole range at a sensitivity of one.
    package static let fullTravel = 84.0
    package static let fineFactor = 0.25

    package struct Change: Equatable {
        package let level: Double
        /// The level crossed one of the sixteen marks the keys stop at.
        package let crossedMark: Bool
        package let hitEnd: Bool

        package init(level: Double, crossedMark: Bool, hitEnd: Bool) {
            self.level = level
            self.crossedMark = crossedMark
            self.hitEnd = hitEnd
        }
    }

    package private(set) var level: Double
    private var exact: Double

    package init(level: Double) {
        let start = level.isFinite ? min(max(level, 0), 1) : 0
        self.level = start
        exact = start
    }

    package mutating func turn(by travel: Double, step: TrackpadLevelStep, sensitivity: Double,
                       fine: Bool) -> Change? {
        guard travel.isFinite, travel != 0 else { return nil }
        let amount = travel / Self.fullTravel * sensitivity * (fine ? Self.fineFactor : 1)
        exact = min(max(exact + amount, 0), 1)
        let stops = Double(fine ? max(step.count, 64) : step.count)
        // Rounded toward where the finger came from, so a level between two
        // stops never first moves backwards.
        let next = travel > 0 ? (exact * stops + 1e-9).rounded(.down) / stops
                              : (exact * stops - 1e-9).rounded(.up) / stops
        guard travel > 0 ? next > level : next < level else { return nil }
        let crossed = Int((level * 16 + 1e-9).rounded(.down)) != Int((next * 16 + 1e-9).rounded(.down))
        level = next
        return Change(level: next, crossedMark: crossed, hitEnd: next <= 0 || next >= 1)
    }
}
