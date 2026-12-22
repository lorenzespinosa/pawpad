// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// Decides which scroll events a slide keeps from the page below it. Swallowing
/// a scroll means swallowing the momentum it leaves behind as well.
package struct TrackpadScrollHold {
    /// A flick at the end of a slide still belongs to the slide.
    package static let afterSlide = 0.25

    private static let began: Int64 = 1
    private static let changed: Int64 = 2
    private static let mayBegin: Int64 = 128

    /// The event just let through is the first the page sees of its scroll,
    /// so it has to be handed on as the beginning.
    package private(set) var beginsLate = false
    private var heldGesture = false
    private var heldUntil = -Double.infinity

    package init() {}

    package mutating func released(at time: Double) { heldUntil = time + Self.afterSlide }

    /// `phase` and `momentum` are the event's own fields; zero means none.
    package mutating func swallows(phase: Int64, momentum: Int64, holding: Bool, at time: Double) -> Bool {
        beginsLate = false
        // A wheel has neither phase, and no slide ever claims it.
        guard phase != 0 || momentum != 0 else { return false }
        if holding || time <= heldUntil {
            heldGesture = true
            return true
        }
        if momentum != 0 { return heldGesture }
        if heldGesture, phase != Self.began, phase != Self.mayBegin {
            // An end without a beginning would only confuse the page.
            guard phase == Self.changed else { return true }
            beginsLate = true
        }
        heldGesture = false
        return false
    }
}
