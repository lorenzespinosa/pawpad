// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import ApplicationServices
import PawpadCore

/// Trackpad edges: slides that change a level, double taps that run an action
/// and the two edge swipes.
///
/// Frames are read on the framework's thread, where the recognizer decides at
/// once, so the event tap always answers with the current state whatever the
/// main thread is doing. Everything that acts on a gesture runs on the main
/// thread. Slides need no permission; keeping the page still, dropping tap to
/// click's clicks and pressing keys need Accessibility.
final class TrackpadEdgeService: ObservableObject {
    static let shared = TrackpadEdgeService()

    /// The slider in use, for the drawing in Settings.
    @Published private(set) var liveSlider: TrackpadSlider?

    private struct Engine {
        var recognizer: TrackpadEdgeRecognizer
        let deviceID: UInt64
        var lastFrame = 0.0
        /// Where the pointer was when the fingers landed.
        var anchor: CGPoint?
    }

    private struct Session {
        let key: UInt
        let deviceID: UInt64
        let slider: TrackpadSlider
        let target: LevelTarget
        var dial: TrackpadLevelDial
    }

    /// Guards everything the framework's and the pointer's threads share.
    private let lock = NSLock()
    private var engines: [UInt: Engine] = [:]
    private var settings = TrackpadEdgeSettings()
    private var scrollHold = TrackpadScrollHold()
    private var swallowingClick = false
    private var tap: CFMachPort?

    // Main thread only.
    private var source: CFRunLoopSource?
    private var running = false
    private var session: Session?
    private var pointerAnchor: CGPoint?
    private var watchdog: DispatchSourceTimer?
    private let ticker = TrackpadTicker()

    private init() {}

    // MARK: - Lifecycle

    func sync(_ wanted: TrackpadEdgeSettings, paused: Bool) {
        guard wanted.wantsTouches, !paused, SessionActivity.shared.isActive else {
            suspend()
            return
        }
        let changed = lock.withLock { () -> Bool in
            guard settings != wanted else { return false }
            settings = wanted
            return true
        }
        if !running {
            running = true
            TouchReader.shared.set(.edges, wants: true)
            rebuildEngines()
        } else if changed {
            rebuildEngines()
        }
        if AXIsProcessTrusted() { installTap() } else { removeTap() }
    }

    /// Stops everything: paused, a session switched away, and quitting.
    func suspend() {
        guard running else { return }
        running = false
        TouchReader.shared.set(.edges, wants: false)
        removeTap()
        endSession()
        ticker.stop()
        lock.withLock {
            engines = [:]
            scrollHold = TrackpadScrollHold()
            swallowingClick = false
        }
    }

    func padsChanged() {
        guard running else { return }
        rebuildEngines()
    }

    private func rebuildEngines() {
        endSession()
        lock.withLock {
            engines = Dictionary(uniqueKeysWithValues: TouchReader.shared.pads.map { pad in
                (pad.key, Engine(recognizer: TrackpadEdgeRecognizer(
                    map: TrackpadEdgeMap(settings: settings, surface: pad.surface)), deviceID: pad.deviceID))
            })
        }
    }

    // MARK: - Frames (the framework's thread)

    func read(_ frame: TouchFrame, from key: UInt) {
        guard let contacts = frame.contacts else { return }
        let now = ProcessInfo.processInfo.systemUptime
        // The keyboard and the pointer only matter while something can start.
        // Asking for them can wait on the window server, which may itself be
        // waiting on the event tap, so it never happens under the lock.
        let (landing, undecided, ignoresTyping, needsModifier) = lock.withLock {
            (engines[key]?.recognizer.lands(contacts) ?? false, engines[key]?.recognizer.isUndecided ?? false,
             settings.ignoresTyping, settings.needsModifier)
        }
        var sinceKey = Double.infinity
        var allowed = true
        if ignoresTyping, landing || undecided {
            sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        }
        if needsModifier, landing {
            allowed = !CGEventSource.flagsState(.combinedSessionState)
                .isDisjoint(with: [.maskSecondaryFn, .maskAlternate])
        }
        // A finger landing while another holds the button down is dragging.
        if landing, CGEventSource.buttonState(.combinedSessionState, button: .left) { allowed = false }
        let landedAt = landing ? CGEvent(source: nil)?.location : nil

        lock.lock()
        guard var engine = engines[key] else {
            lock.unlock()
            return
        }
        let wasSliding = engine.recognizer.isSliding
        // A thumb may have rested since long before the pointer came here.
        if !wasSliding, let landedAt { engine.anchor = landedAt }
        let events = engine.recognizer.read(contacts, at: now, sinceKey: sinceKey, allowed: allowed)
        if wasSliding, !engine.recognizer.isSliding { scrollHold.released(at: now) }
        engine.lastFrame = now
        engines[key] = engine
        let awaitsRegrip = engine.recognizer.awaitsRegrip
        let anchor = engine.anchor
        lock.unlock()

        if !events.isEmpty {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.running else { return }
                for event in events { self.handle(event, from: key, anchor: anchor) }
            }
        }
        if awaitsRegrip {
            DispatchQueue.main.asyncAfter(deadline: .now() + TrackpadEdgeRecognizer.Timing.regrip + 0.01) {
                [weak self] in self?.expireSlide(on: key)
            }
        }
    }

    /// With no finger left on the pad there may be no further frame to end on.
    private func expireSlide(on key: UInt) {
        let now = ProcessInfo.processInfo.systemUptime
        let events = lock.withLock { () -> [TrackpadEdgeRecognizer.Event] in
            let events = engines[key]?.recognizer.expire(at: now) ?? []
            if !events.isEmpty { scrollHold.released(at: now) }
            return events
        }
        for event in events { handle(event, from: key, anchor: nil) }
    }

    // MARK: - Gestures (main thread)

    private func handle(_ event: TrackpadEdgeRecognizer.Event, from key: UInt, anchor: CGPoint?) {
        let (settings, deviceID) = lock.withLock { (self.settings, engines[key]?.deviceID ?? 0) }
        switch event {
        case .slideBegan(let slider):
            endSession()
            guard let (target, value) = LevelTarget.current(for: settings.level(for: slider)) else {
                lock.withLock { engines[key]?.recognizer.dropSlide() }
                return
            }
            session = Session(key: key, deviceID: deviceID, slider: slider, target: target,
                              dial: TrackpadLevelDial(level: value))
            liveSlider = slider
            if settings.holdsPointer { holdPointer(at: anchor) }
            startWatchdog()
        case .slideMoved(let slider, let travel):
            guard var session, session.key == key, session.slider == slider else { return }
            let fine = settings.fineWithModifiers && CGEventSource.flagsState(.combinedSessionState)
                .isSuperset(of: [.maskShift, .maskAlternate])
            let change = session.dial.turn(by: travel, step: settings.step,
                                           sensitivity: settings.sensitivity, fine: fine)
            self.session = session
            guard let change else { return }
            session.target.apply(change.level)
            if settings.showsBar {
                SideBar.show(settings.level(for: slider), level: change.level, slider: slider)
            }
            if change.hitEnd {
                ticker.thump(settings.haptics, on: deviceID)
            } else if change.crossedMark || fine || settings.step != .smooth {
                ticker.tick(settings.haptics, on: deviceID)
            }
        case .slideEnded:
            guard session?.key == key else { return }
            endSession()
        case .trackSwipe(let right):
            ticker.thump(settings.haptics, on: deviceID)
            TrickRunner.changeTrack(forward: right != settings.trackSwipeReversed)
        case .pulledDown:
            ticker.thump(settings.haptics, on: deviceID)
            TrickRunner.openControlCenter()
        case .doubleTap(let section):
            ticker.thump(settings.haptics, on: deviceID)
            TrickRunner.run(settings.action(for: section))
        }
    }

    private func endSession() {
        watchdog?.cancel()
        watchdog = nil
        session = nil
        if liveSlider != nil { liveSlider = nil }
        releasePointer()
    }

    /// A pad that sleeps or disconnects mid-slide stops sending frames, and
    /// the pointer must not stay hidden waiting for one.
    private func startWatchdog() {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.setEventHandler { [weak self] in
            guard let self, let key = self.session?.key else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let silent = self.lock.withLock { () -> Bool in
                guard var engine = self.engines[key] else { return true }
                guard now - engine.lastFrame > 1 else { return false }
                _ = engine.recognizer.reset()
                self.engines[key] = engine
                return true
            }
            if silent { self.endSession() }
        }
        timer.resume()
        watchdog = timer
    }

    // MARK: - Pointer (main thread)

    /// The fingers moved a little before the slide was one, so the pointer
    /// goes back to where they landed.
    private func holdPointer(at anchor: CGPoint?) {
        guard pointerAnchor == nil, let point = anchor ?? CGEvent(source: nil)?.location else { return }
        pointerAnchor = point
        BackgroundCursor.setAllowed(true)
        CGDisplayHideCursor(CGMainDisplayID())
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    private func releasePointer() {
        guard let point = pointerAnchor else { return }
        pointerAnchor = nil
        CGWarpMouseCursorPosition(point)
        // Joining them again right after a warp also ends the short pause a
        // warp puts on the mouse.
        CGAssociateMouseAndMouseCursorPosition(1)
        BackgroundCursor.setAllowed(true)
        CGDisplayShowCursor(CGMainDisplayID())
        BackgroundCursor.setAllowed(false)
    }

    // MARK: - Event tap (pointer thread)

    /// Touch gestures, which carry the swipes that open other panels.
    private static let gestureEvent: UInt32 = 29

    private func installTap() {
        guard lock.withLock({ tap }) == nil else { return }
        let types: [CGEventType] = [.scrollWheel, .leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown]
        let mask = types.reduce(CGEventMask(1) << Self.gestureEvent) { $0 | CGEventMask(1) << $1.rawValue }
        guard let port = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let service = Unmanaged<TrackpadEdgeService>.fromOpaque(context).takeUnretainedValue()
                return service.passes(type, event) ? Unmanaged.passUnretained(event) : nil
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
    }

    private func removeTap() {
        let port = lock.withLock { () -> CFMachPort? in
            defer { tap = nil }
            return tap
        }
        if let port { CGEvent.tapEnable(tap: port, enable: false) }
        if let source { PointerTapRunLoop.remove(source, invalidating: port) }
        source = nil
    }

    private func passes(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            let port = lock.withLock { () -> CFMachPort? in
                swallowingClick = false
                return tap
            }
            switch DisabledTapRecovery(tapHeld: port != nil,
                                       tapShouldRun: AXIsProcessTrusted() && SessionActivity.shared.isActive) {
            case .rearm: if let port { CGEvent.tapEnable(tap: port, enable: true) }
            case .tearDown: DispatchQueue.main.async { Preferences.shared.syncServices() }
            case .leaveStopped: break
            }
            return true
        }
        let now = ProcessInfo.processInfo.systemUptime
        return lock.withLock {
            let holds = settings.holdsScrolling && engines.values.contains { $0.recognizer.holdsScrolling }
            switch type {
            case .scrollWheel:
                guard settings.holdsScrolling else { return true }
                if scrollHold.swallows(
                    phase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
                    momentum: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
                    holding: holds, at: now) { return false }
                if scrollHold.beginsLate {
                    event.setIntegerValueField(.scrollWheelEventScrollPhase,
                                               value: Int64(CGScrollPhase.began.rawValue))
                }
                return true
            case .leftMouseDown:
                swallowingClick = engines.values.contains { $0.recognizer.swallowsClick(at: now) }
                if !swallowingClick { notePress() }
                return !swallowingClick
            case .leftMouseDragged: return !swallowingClick
            case .leftMouseUp:
                defer { swallowingClick = false }
                return !swallowingClick
            case .rightMouseDown:
                notePress()
                return true
            default:
                // A touch gesture is only kept back once it is a slide. Before
                // that it may still be the system's.
                return !(type.rawValue == Self.gestureEvent && settings.holdsScrolling
                         && engines.values.contains { $0.recognizer.isSliding })
            }
        }
    }

    /// Under `lock`.
    private func notePress() {
        for key in engines.keys { engines[key]?.recognizer.buttonPressed() }
    }
}
