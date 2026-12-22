// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// What to do with an incoming physical trackpad press.
package enum MiddleClickAction: Equatable {
    case transform
    case passThrough
    /// A second synthesized click right on the heels of a transformed one
    /// (tap to click fires an extra click as the fingers release): passing it
    /// through would open in the same tab, transforming it would open a
    /// second tab, so it is dropped.
    case swallow
}

package enum MiddleClickSupport {
    /// How recent the last contact frame must be for its finger count to
    /// describe "now". Frames stream continuously while fingers touch the
    /// trackpad, so anything older means the fingers already lifted.
    package static let fingerFreshness: TimeInterval = 0.25

    /// The fingers must have been resting this long before the press: a
    /// click that arrives together with the last finger's touchdown is a
    /// synthesized tap to click, not a press (a real press needs the fingers
    /// on the pad before the force builds up).
    package static let minimumSettle: TimeInterval = 0.04

    /// Window after a transformed click in which another qualifying click is
    /// treated as a synthesizer bounce and dropped.
    package static let repeatGuard: TimeInterval = 0.30

    /// While macOS three-finger drag is on it owns three-finger touches: it
    /// synthesizes clicks from unpressed contact that look exactly like real
    /// presses here, so the press moves to four fingers, as the tap does.
    package static func pressFingers(systemDragGestureEnabled: Bool) -> Int {
        systemDragGestureEnabled ? 4 : 3
    }

    /// Decides what an incoming press becomes. Only real presses count: taps,
    /// swipes and resting fingers never click.
    package static func actionForClick(fingerCount: Int,
                                       frameAge: TimeInterval,
                                       settledFor: TimeInterval,
                                       sinceLastTransformEnd: TimeInterval?,
                                       systemDragGestureEnabled: Bool) -> MiddleClickAction {
        guard fingerCount == pressFingers(systemDragGestureEnabled: systemDragGestureEnabled),
              frameAge >= 0, frameAge <= fingerFreshness else {
            return .passThrough
        }
        if let sinceLastTransformEnd, sinceLastTransformEnd >= 0,
           sinceLastTransformEnd < repeatGuard {
            return .swallow
        }
        guard settledFor >= minimumSettle else { return .passThrough }
        return .transform
    }

    // MARK: - Tap to middle click (opt-in)

    /// A touch that lasts longer than this is a rest or a press, not a tap.
    package static let tapMaxDuration: TimeInterval = 0.35

    /// How far the fingers' average position may travel (normalized trackpad
    /// units, 0...1 across the pad) before the touch counts as a swipe. Space
    /// switching and Mission Control travel far past this.
    package static let tapMovementLimit = 0.03

    /// How much the fingers' spread (mean distance from their centroid) may
    /// change before the touch counts as a pinch. A pinch or spread keeps the
    /// centroid still, so the movement limit alone would let Launchpad and
    /// show-desktop gestures fire a phantom middle click.
    package static let tapSpreadChangeLimit = 0.04

    /// Briefly ignore tap candidates after ordinary typing so incidental
    /// trackpad contact cannot move focus while the user is entering text.
    package static let tapKeyboardIdle: TimeInterval = 0.5

    /// Any other finger count means off.
    package static func sanitizedTapFingers(_ fingers: Int) -> Int {
        fingers == 3 || fingers == 4 ? fingers : 0
    }

    /// Decides whether a finished touch was a deliberate tap. `tapFingers` is
    /// the user's chosen count (3 or 4); with the system three-finger drag
    /// gesture enabled a three-finger tap belongs to macOS, so only the
    /// four-finger option stays available.
    package static func tapShouldFire(duration: TimeInterval,
                                      maxMovement: Double,
                                      maxSpreadChange: Double,
                                      exceededFingerCount: Bool,
                                      buttonPressedDuring: Bool,
                                      positionUnavailable: Bool,
                                      systemDragGestureEnabled: Bool,
                                      tapFingers: Int,
                                      secondsSinceLastKeyDown: TimeInterval = .infinity) -> Bool {
        guard tapFingers == 3 || tapFingers == 4 else { return false }
        guard !exceededFingerCount, !buttonPressedDuring, !positionUnavailable else { return false }
        guard secondsSinceLastKeyDown >= tapKeyboardIdle else { return false }
        guard duration > 0, duration <= tapMaxDuration else { return false }
        guard maxMovement <= tapMovementLimit else { return false }
        guard maxSpreadChange <= tapSpreadChangeLimit else { return false }
        if tapFingers == 3, systemDragGestureEnabled { return false }
        return true
    }
}

/// The fingers on one trackpad, as middle click sees them. Each pad keeps its
/// own, so a hand resting on one never spoils a click on another.
package struct MiddleTouchTracker {
    private var fingerCount = 0
    private var lastFrame: TimeInterval = 0
    /// When the contact count last changed, for the press settle guard.
    private var countSince: TimeInterval = 0

    // A tap candidate starts when the chosen finger count lands, collects
    // movement, and is judged when every finger lifts.
    private var startedAt: TimeInterval?
    private var startShape: TouchFrame.Shape?
    private var maxMovement = 0.0
    private var maxSpreadChange = 0.0
    private var exceededCount = false
    private var sawButton = false
    private var positionUnavailable = false

    package init() {}

    /// A physical click during the touch belongs to the press path.
    package mutating func buttonPressed() {
        if startedAt != nil { sawButton = true }
    }

    package func action(at now: TimeInterval, sinceLastTransformEnd: TimeInterval?,
                        systemDragGestureEnabled: Bool) -> MiddleClickAction {
        MiddleClickSupport.actionForClick(fingerCount: fingerCount, frameAge: now - lastFrame,
                                          settledFor: now - countSince,
                                          sinceLastTransformEnd: sinceLastTransformEnd,
                                          systemDragGestureEnabled: systemDragGestureEnabled)
    }

    /// Takes one frame in. Returns true when it ends a tap that should click.
    /// `sinceKey` is only asked for when a candidate is about to be judged.
    package mutating func read(_ frame: TouchFrame, at now: TimeInterval, tapFingers: Int,
                               systemDragGestureEnabled: Bool, sinceKey: () -> TimeInterval) -> Bool {
        if frame.count != fingerCount { countSince = now }
        fingerCount = frame.count
        lastFrame = now
        guard tapFingers > 0 else { return false }

        if frame.count == 0 {
            defer { resetTap() }
            guard let startedAt else { return false }
            return MiddleClickSupport.tapShouldFire(duration: now - startedAt,
                                                    maxMovement: maxMovement,
                                                    maxSpreadChange: maxSpreadChange,
                                                    exceededFingerCount: exceededCount,
                                                    buttonPressedDuring: sawButton,
                                                    positionUnavailable: positionUnavailable,
                                                    systemDragGestureEnabled: systemDragGestureEnabled,
                                                    tapFingers: tapFingers,
                                                    secondsSinceLastKeyDown: sinceKey())
        }
        if frame.count > tapFingers {
            exceededCount = true
            return false
        }
        // Fewer fingers are landing or lifting mid-touch; the candidate stays
        // as it is until the pad empties.
        guard frame.count == tapFingers else { return false }
        if startedAt == nil {
            guard !exceededCount else { return false }
            startedAt = now
            startShape = frame.shape
            positionUnavailable = frame.shape == nil
        } else if let startShape, let shape = frame.shape {
            maxMovement = max(maxMovement, abs(shape.x - startShape.x), abs(shape.y - startShape.y))
            maxSpreadChange = max(maxSpreadChange, abs(shape.spread - startShape.spread))
        } else {
            positionUnavailable = true
        }
        return false
    }

    package mutating func resetTap() {
        startedAt = nil
        startShape = nil
        maxMovement = 0
        maxSpreadChange = 0
        exceededCount = false
        sawButton = false
        positionUnavailable = false
    }
}

/// The life of one press: which button events become the middle button, which
/// are dropped, and which pass. Every middle-button down gets exactly one up.
package struct MiddlePress {
    package enum Answer: Equatable { case pass, drop, middle }

    /// A hold this long without a release means the release was lost, and it
    /// must not keep swallowing clicks forever.
    package static let lostAfter: TimeInterval = 10

    private var heldSince: TimeInterval?
    /// A duplicate native down was dropped; its drag and up must be dropped as
    /// well instead of leaking an orphan event or ending the real held click.
    private var dropsSequence = false
    /// When the last transformed click finished, for the bounce guard.
    private var lastEnd: TimeInterval?

    package init() {}

    package var isHeld: Bool { heldSince != nil }

    package func sinceLastEnd(at now: TimeInterval) -> TimeInterval? { lastEnd.map { now - $0 } }

    /// Whether the middle button is down although its release must be long gone.
    package func lostRelease(at now: TimeInterval) -> Bool {
        heldSince.map { now - $0 > Self.lostAfter } ?? false
    }

    /// What a down is before the fingers are asked: a repeat of the press in
    /// progress is dropped whole, and nil means it is a press of its own.
    package mutating func repeatedDown() -> Answer? {
        if dropsSequence { return .drop }
        guard isHeld else { return nil }
        dropsSequence = true
        return .drop
    }

    package mutating func down(_ action: MiddleClickAction, at now: TimeInterval) -> Answer {
        switch action {
        case .passThrough: return .pass
        case .swallow:
            dropsSequence = true
            return .drop
        case .transform:
            heldSince = now
            return .middle
        }
    }

    package func dragged() -> Answer {
        // The dropped duplicate shares its drags with the real held press.
        isHeld ? .middle : dropsSequence ? .drop : .pass
    }

    package mutating func up(at now: TimeInterval) -> Answer {
        if dropsSequence {
            dropsSequence = false
            return .drop
        }
        guard isHeld else { return .pass }
        heldSince = nil
        lastEnd = now
        return .middle
    }

    /// Closes a press whose own release can no longer arrive. True when a
    /// middle-button up has to be sent for it.
    package mutating func release() -> Bool {
        dropsSequence = false
        guard isHeld else { return false }
        heldSince = nil
        return true
    }

    /// A middle click sent from a tap ends here too, so tap to click's own
    /// click right behind it is not turned into a second one.
    package mutating func ended(at now: TimeInterval) { lastEnd = now }

    package mutating func reset() { self = MiddlePress() }
}
