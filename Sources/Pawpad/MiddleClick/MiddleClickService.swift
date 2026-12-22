// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import ApplicationServices
import PawpadCore

/// Middle click for trackpads: a three-finger PHYSICAL click (four while macOS
/// three-finger drag owns three fingers) becomes a middle click, and an opt-in
/// tap mode fires it from a light three or four finger tap. By default taps,
/// swipes and resting fingers never click. Requires Accessibility for the
/// event tap.
final class MiddleClickService: ObservableObject {
    static let shared = MiddleClickService()

    /// The system's own three-finger drag gesture is enabled: it owns
    /// three-finger touches and synthesizes clicks from unpressed contact, so
    /// the press moves to four fingers and Settings shows why.
    @Published private(set) var systemDragGesture = false

    /// Guards everything below: frames arrive on the framework's thread, the
    /// tap callback runs on the pointer thread, and the main thread arms and
    /// tears the feature down.
    private let lock = NSLock()
    private var tap: CFMachPort?
    private var trackers: [UInt: MiddleTouchTracker] = [:]
    private var tapFingers = 0
    private var press = MiddlePress()
    /// The process that received the transformed down. A recovery up targets
    /// the same process even while this app is terminating.
    private var pressTarget: pid_t?
    /// Cached system setting; re-read at most every 2 s, always on the main
    /// thread, never from the event path.
    private var dragGesture: (enabled: Bool, readAt: TimeInterval, refreshing: Bool) = (false, -10, false)

    // Main thread only.
    private var source: CFRunLoopSource?

    private init() {}

    // MARK: - Lifecycle

    func sync(enabled: Bool, tapFingers fingers: Int, paused: Bool) {
        refreshDragGesture()
        lock.withLock {
            let fingers = MiddleClickSupport.sanitizedTapFingers(fingers)
            guard fingers != tapFingers else { return }
            tapFingers = fingers
            for key in trackers.keys { trackers[key]?.resetTap() }
        }
        if enabled, !paused, AXIsProcessTrusted(), SessionActivity.shared.isActive { start() } else { suspend() }
    }

    private func start() {
        guard lock.withLock({ tap }) == nil else { return }
        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .leftMouseDragged,
                                    .rightMouseDown, .rightMouseUp, .rightMouseDragged]
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: types.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue },
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                return Unmanaged<MiddleClickService>.fromOpaque(context).takeUnretainedValue()
                    .handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
            CFMachPortInvalidate(port)
            return
        }
        lock.withLock { tap = port }
        self.source = source
        PointerTapRunLoop.add(source)
        CGEvent.tapEnable(tap: port, enable: true)
        TouchReader.shared.set(.middleClick, wants: true)
        padsChanged()
    }

    func suspend() {
        // Close a transformed press while this process and its event tap are
        // still alive, before tearing down either source.
        releaseHeldButton()
        let port = lock.withLock { () -> CFMachPort? in
            defer { tap = nil }
            return tap
        }
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        if let source { PointerTapRunLoop.remove(source, invalidating: port) }
        source = nil
        TouchReader.shared.set(.middleClick, wants: false)
        lock.withLock {
            press.reset()
            trackers = [:]
        }
    }

    func padsChanged() {
        lock.withLock {
            trackers = tap == nil ? [:] : Dictionary(uniqueKeysWithValues: TouchReader.shared.pads.map {
                ($0.key, MiddleTouchTracker())
            })
        }
    }

    /// For the self-test, which runs on Macs that have no trackpad.
    func pretendPad(_ key: UInt) {
        lock.withLock { trackers[key] = MiddleTouchTracker() }
    }

    // MARK: - Three-finger drag

    /// Settings calls this when it appears, so its note reflects reality.
    func refreshDragGesture() {
        let enabled = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"]
            .contains { domain in
                (CFPreferencesCopyAppValue("TrackpadThreeFingerDrag" as CFString, domain as CFString) as? NSNumber)?
                    .boolValue ?? false
            }
        lock.withLock { dragGesture = (enabled, ProcessInfo.processInfo.systemUptime, false) }
        if systemDragGesture != enabled { systemDragGesture = enabled }
    }

    /// Answers from the cache: a stale answer refreshes behind the press and
    /// applies to the next one.
    private func dragGestureEnabled(at now: TimeInterval) -> Bool {
        let (enabled, stale) = lock.withLock { () -> (Bool, Bool) in
            let stale = now - dragGesture.readAt > 2 && !dragGesture.refreshing
            if stale { dragGesture.refreshing = true }
            return (dragGesture.enabled, stale)
        }
        if stale { DispatchQueue.main.async { [weak self] in self?.refreshDragGesture() } }
        return enabled
    }

    // MARK: - Frames (the framework's thread)

    func read(_ frame: TouchFrame, from key: UInt) {
        let now = ProcessInfo.processInfo.systemUptime
        // Asking about the keyboard can wait on the window server, which may
        // be waiting on the tap, so it happens before the lock is taken.
        let judges = frame.count == 0 && lock.withLock { tapFingers > 0 && trackers[key] != nil }
        let sinceKey = judges
            ? CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) : .infinity
        let tapped = lock.withLock { () -> Bool in
            guard var tracker = trackers[key] else { return false }
            defer { trackers[key] = tracker }
            return tracker.read(frame, at: now, tapFingers: tapFingers,
                                systemDragGestureEnabled: dragGesture.enabled, sinceKey: { sinceKey })
        }
        if tapped { DispatchQueue.main.async { [weak self] in self?.postMiddleClick() } }
    }

    /// A judged tap becomes a full middle click at the pointer.
    private func postMiddleClick() {
        guard lock.withLock({ tap }) != nil else { return }
        let position = CGEvent(source: nil)?.location ?? .zero
        let source = CGEventSource(stateID: .hidSystemState)
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            let event = CGEvent(mouseEventSource: source, mouseType: type,
                                mouseCursorPosition: position, mouseButton: .center)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.post(tap: .cghidEventTap)
        }
        lock.withLock { press.ended(at: ProcessInfo.processInfo.systemUptime) }
    }

    // MARK: - Event tap (pointer thread)

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let now = ProcessInfo.processInfo.systemUptime
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            recoverTap()
            return pass
        case .leftMouseDown, .rightMouseDown:
            return answer(down(event, at: now), event, as: .otherMouseDown)
        case .leftMouseDragged, .rightMouseDragged:
            return answer(lock.withLock { press.dragged() }, event, as: .otherMouseDragged)
        case .leftMouseUp, .rightMouseUp:
            return answer(lock.withLock { press.up(at: now) }, event, as: .otherMouseUp)
        default:
            return pass
        }
    }

    /// Rewrites the event in place: same position, timestamp and modifiers,
    /// but a middle-button event instead of its native button.
    private func answer(_ answer: MiddlePress.Answer, _ event: CGEvent,
                        as type: CGEventType) -> Unmanaged<CGEvent>? {
        switch answer {
        case .pass: break
        case .drop: return nil
        case .middle:
            event.type = type
            event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
        }
        return Unmanaged.passUnretained(event)
    }

    private func down(_ event: CGEvent, at now: TimeInterval) -> MiddlePress.Answer {
        let lost = lock.withLock { () -> Bool in
            for key in trackers.keys { trackers[key]?.buttonPressed() }
            return press.lostRelease(at: now)
        }
        // The release posts an event and waits for it, so no lock is held.
        if lost { releaseHeldButton() }
        let drag = dragGestureEnabled(at: now)
        let target = event.getIntegerValueField(.eventTargetUnixProcessID)
        return lock.withLock {
            if let repeated = press.repeatedDown() { return repeated }
            let sinceEnd = press.sinceLastEnd(at: now)
            let actions = trackers.values.map {
                $0.action(at: now, sinceLastTransformEnd: sinceEnd, systemDragGestureEnabled: drag)
            }
            // The pad under the hand decides; the others only have to pass.
            let action = actions.first { $0 != .passThrough } ?? .passThrough
            if action == .transform { pressTarget = target > 0 ? pid_t(target) : nil }
            return press.down(action, at: now)
        }
    }

    private func recoverTap() {
        releaseHeldButton()
        let port = lock.withLock { tap }
        switch DisabledTapRecovery(tapHeld: port != nil,
                                   tapShouldRun: AXIsProcessTrusted() && SessionActivity.shared.isActive) {
        case .rearm: if let port { CGEvent.tapEnable(tap: port, enable: true) }
        case .tearDown: DispatchQueue.main.async { Preferences.shared.syncServices() }
        case .leaveStopped: break
        }
    }

    /// A transformed down must always get its matching middle-button up, even
    /// when the native release was lost or the event tap is being torn down.
    private func releaseHeldButton() {
        let (held, target) = lock.withLock { () -> (Bool, pid_t?) in
            defer { pressTarget = nil }
            return (press.release(), pressTarget)
        }
        guard held else { return }
        let event = CGEvent(mouseEventSource: CGEventSource(stateID: .hidSystemState),
                            mouseType: .otherMouseUp,
                            mouseCursorPosition: CGEvent(source: nil)?.location ?? .zero,
                            mouseButton: .center)
        if let target { event?.postToPid(target) } else { event?.post(tap: .cghidEventTap) }
        // Posting is asynchronous. While quitting, keep this process alive just
        // long enough for the window server to deliver the up.
        Thread.sleep(forTimeInterval: 0.02)
        lock.withLock { press.ended(at: ProcessInfo.processInfo.systemUptime) }
    }
}
