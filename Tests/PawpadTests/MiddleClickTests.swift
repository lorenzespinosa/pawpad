// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation
import PawpadCore

enum MiddleClickTests {
    static func run(_ suite: TestSuite) {
        presses(suite)
        tapRules(suite)
        taps(suite)
        pressLife(suite)
    }

    private static func shape(_ x: Double = 0.5, _ y: Double = 0.5, spread: Double = 0.1) -> TouchFrame.Shape {
        TouchFrame.Shape(x: x, y: y, spread: spread)
    }

    /// Plays frames into one pad's tracker.
    private struct Pad {
        var tracker = MiddleTouchTracker()
        var time = 100.0
        var tapFingers = 0
        var dragGesture = false
        var sinceKey = Double.infinity
        var fired = 0

        mutating func fingers(_ count: Int, for seconds: Double = 0.008, at shape: TouchFrame.Shape? = MiddleClickTests.shape()) {
            for _ in 0..<max(1, Int((seconds / 0.008).rounded())) {
                time += 0.008
                let key = sinceKey
                if tracker.read(TouchFrame(count: count, contacts: nil, shape: count == 0 ? nil : shape), at: time,
                                tapFingers: tapFingers, systemDragGestureEnabled: dragGesture,
                                sinceKey: { key }) { fired += 1 }
            }
        }

        func press(after wait: Double = 0, sinceEnd: Double? = nil) -> MiddleClickAction {
            tracker.action(at: time + wait, sinceLastTransformEnd: sinceEnd, systemDragGestureEnabled: dragGesture)
        }
    }

    // MARK: - Pressing

    private static func presses(_ suite: TestSuite) {
        var pad = Pad()
        suite.expect(pad.press() == .passThrough, "a click with no finger seen is an ordinary click")
        pad.fingers(1, for: 0.2)
        suite.expect(pad.press() == .passThrough, "one finger clicks normally")
        pad.fingers(2, for: 0.2)
        suite.expect(pad.press() == .passThrough, "two fingers click normally")
        pad.fingers(3, for: 0.1)
        suite.expect(pad.press() == .transform, "three resting fingers pressing are a middle click")
        suite.expect(pad.press(after: 0.3) == .passThrough, "fingers seen too long ago do not count")
        suite.expect(pad.press(sinceEnd: 0.1) == .swallow, "a second click right behind it is dropped")
        suite.expect(pad.press(sinceEnd: 0.4) == .transform, "a deliberate second one is not")
        pad.fingers(4, for: 0.1)
        suite.expect(pad.press() == .passThrough, "four fingers are not three")
        pad.fingers(3)
        suite.expect(pad.press() == .passThrough, "a click arriving with the last finger is tap to click")

        pad = Pad(dragGesture: true)
        pad.fingers(3, for: 0.1)
        suite.expect(pad.press() == .passThrough, "with three-finger drag on, three fingers belong to macOS")
        pad.fingers(4, for: 0.1)
        suite.expect(pad.press() == .transform, "and four fingers are the middle click")

        var other = Pad()
        other.fingers(1, for: 0.5)
        pad = Pad()
        pad.fingers(3, for: 0.1)
        suite.expect(pad.press() == .transform && other.press() == .passThrough,
                     "a thumb resting on one trackpad does not spoil a click on another")
    }

    // MARK: - Tapping

    private static func tapRules(_ suite: TestSuite) {
        func fires(_ duration: Double = 0.15, move: Double = 0.01, spread: Double = 0.01, extra: Bool = false,
                   button: Bool = false, unknown: Bool = false, drag: Bool = false, fingers: Int = 3,
                   key: Double = .infinity) -> Bool {
            MiddleClickSupport.tapShouldFire(duration: duration, maxMovement: move, maxSpreadChange: spread,
                                             exceededFingerCount: extra, buttonPressedDuring: button,
                                             positionUnavailable: unknown, systemDragGestureEnabled: drag,
                                             tapFingers: fingers, secondsSinceLastKeyDown: key)
        }
        suite.expect(MiddleClickSupport.sanitizedTapFingers(3) == 3 && MiddleClickSupport.sanitizedTapFingers(4) == 4
                     && MiddleClickSupport.sanitizedTapFingers(5) == 0 && MiddleClickSupport.sanitizedTapFingers(-1) == 0,
                     "any other tap finger count means off")
        suite.expect(fires(), "a quick still three-finger tap fires")
        suite.expect(!fires(key: 0.1), "stray contact while typing never fires")
        suite.expect(fires(key: 1), "taps resume once the keyboard settles")
        suite.expect(!fires(move: 0.2), "a swipe never fires the tap")
        suite.expect(!fires(0.8), "resting fingers never fire the tap")
        suite.expect(!fires(button: true), "a physical click during the touch belongs to the press path")
        suite.expect(!fires(extra: true), "extra fingers cancel the tap")
        suite.expect(!fires(unknown: true), "unreadable positions stand the tap down")
        suite.expect(!fires(drag: true), "a three-finger tap stands down while three-finger drag owns it")
        suite.expect(fires(drag: true, fingers: 4), "a four-finger tap stays available beside it")
        suite.expect(!fires(spread: 0.2, fingers: 4), "a pinch never fires the tap even with a still center")
    }

    private static func taps(_ suite: TestSuite) {
        var pad = Pad(tapFingers: 3)
        pad.fingers(1); pad.fingers(2); pad.fingers(3, for: 0.1); pad.fingers(2); pad.fingers(0)
        suite.expect(pad.fired == 1, "fingers landing and lifting one by one are still one tap")
        pad.fingers(3, for: 0.1); pad.fingers(0)
        suite.expect(pad.fired == 2, "the next tap counts too")

        pad = Pad()
        pad.fingers(3, for: 0.1); pad.fingers(0)
        suite.expect(pad.fired == 0, "taps are off until chosen")
        pad = Pad(tapFingers: 3)
        pad.fingers(3); pad.fingers(4); pad.fingers(3); pad.fingers(0)
        suite.expect(pad.fired == 0, "a fourth finger makes it something else")
        pad.fingers(3, for: 0.1); pad.fingers(0)
        suite.expect(pad.fired == 1, "only for that touch")
        pad = Pad(tapFingers: 3)
        pad.fingers(3); pad.fingers(3, at: shape(0.7)); pad.fingers(0)
        suite.expect(pad.fired == 0, "a three-finger swipe is not a tap")
        pad = Pad(tapFingers: 4)
        pad.fingers(4); pad.fingers(4, at: shape(spread: 0.2)); pad.fingers(0)
        suite.expect(pad.fired == 0, "a four-finger pinch is not a tap")
        pad = Pad(tapFingers: 3)
        pad.fingers(3); pad.tracker.buttonPressed(); pad.fingers(3); pad.fingers(0)
        suite.expect(pad.fired == 0, "a press is not also a tap")
        pad = Pad(tapFingers: 3)
        pad.fingers(3); pad.fingers(3, at: nil); pad.fingers(0)
        suite.expect(pad.fired == 0, "a frame it cannot read ends the candidate")
        pad = Pad(tapFingers: 3, sinceKey: 0.1)
        pad.fingers(3, for: 0.1); pad.fingers(0)
        suite.expect(pad.fired == 0, "a hand brushing the pad while typing is not a tap")
        pad = Pad(tapFingers: 3)
        pad.fingers(3, for: 0.6); pad.fingers(0)
        suite.expect(pad.fired == 0, "three resting fingers are not a tap")
    }

    // MARK: - One down, one up

    private static func pressLife(_ suite: TestSuite) {
        var press = MiddlePress()
        suite.expect(press.repeatedDown() == nil && press.down(.passThrough, at: 1) == .pass
                     && press.dragged() == .pass && press.up(at: 1.1) == .pass,
                     "an ordinary click passes from start to end")
        suite.expect(press.sinceLastEnd(at: 2) == nil, "and arms nothing")

        suite.expect(press.down(.transform, at: 2) == .middle && press.isHeld && press.dragged() == .middle
                     && press.up(at: 2.2) == .middle && !press.isHeld,
                     "a middle click is the middle button for its down, drag and up")
        suite.expectClose(press.sinceLastEnd(at: 2.3) ?? -1, 0.1, "the bounce guard counts from its end")
        suite.expect(press.down(.swallow, at: 2.3) == .drop && press.dragged() == .drop && press.up(at: 2.4) == .drop,
                     "a bounced click is dropped whole, never half")
        suite.expect(press.down(.passThrough, at: 3) == .pass && press.up(at: 3.1) == .pass, "the next click passes")

        press = MiddlePress()
        _ = press.down(.transform, at: 5)
        suite.expect(press.repeatedDown() == .drop && press.repeatedDown() == .drop && press.up(at: 5.1) == .drop
                     && press.isHeld && press.up(at: 5.2) == .middle,
                     "a duplicate press goes with its own release, and the real one still ends")

        press = MiddlePress()
        _ = press.down(.transform, at: 10)
        suite.expect(!press.lostRelease(at: 15) && press.lostRelease(at: 21), "a release missing for 10 s is lost")
        suite.expect(press.release() && !press.isHeld && !press.release(),
                     "closing it sends one up, and only one")
        suite.expect(press.repeatedDown() == nil, "and clicks work again")

        press = MiddlePress()
        press.ended(at: 30)
        var pad = Pad()
        pad.fingers(3, for: 0.1)
        suite.expect(pad.press(sinceEnd: press.sinceLastEnd(at: 30.1)) == .swallow,
                     "tap to click's own click behind a three-finger tap is dropped")
    }
}
