// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import PawpadCore
import SwiftUI

/// `Pawpad --selftest [folder]`: what a Mac without a trackpad can check. It
/// looks up every private call Pawpad depends on, plays touches through the
/// real services where the permission allows it, and draws the windows.
///
/// It proves the parts are connected on this macOS. It does not prove that a
/// trick feels right on a real trackpad.
enum SelfTest {
    private static var failures = 0

    @MainActor
    static func run(picturesTo folder: URL?) -> Never {
        NSApp.setActivationPolicy(.accessory)
        print("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        privateCalls()
        AppDelegate.connect()
        middleClick()
        if let folder { pictures(to: folder) }
        print(failures == 0 ? "SELFTEST OK" : "SELFTEST FAILED (\(failures))")
        exit(failures == 0 ? 0 : 1)
    }

    private static func expect(_ condition: Bool, _ message: String) {
        print("\(condition ? "ok  " : "FAIL") \(message)")
        if !condition { failures += 1 }
    }

    private static func note(_ message: String) { print("note \(message)") }

    private static func wait(_ seconds: Double) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    // MARK: - Private calls

    private static func privateCalls() {
        expect(TouchReader.isSupported, "MultitouchSupport has every call the touch reader needs")
        expect(MultitouchBridge.surface != nil && MultitouchBridge.deviceID != nil,
               "it also reports a trackpad's size and id")
        expect(MultitouchBridge.createActuator != nil && MultitouchBridge.openActuator != nil
               && MultitouchBridge.actuate != nil, "it has the calls for haptics")
        expect(BuiltInDisplay.isSupported, "DisplayServices can read and set brightness")
        note("built-in display: \(BuiltInDisplay.brightness.map { "\($0)" } ?? "none here")")
        note("volume: \(SystemVolume.level.map { "\($0)" } ?? "none here"), muted: \(SystemVolume.isMuted.map { "\($0)" } ?? "no switch here")")
        note("keyboard light: \(KeyboardLight.shared?.level.map { "\($0)" } ?? "none here")")
        expect(NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.exposelauncher") != nil,
               "macOS has the launcher for Mission Control and Show Desktop")
        expect(FileManager.default.isExecutableFile(atPath: "/usr/bin/shortcuts"), "macOS has the shortcuts command")
    }

    // MARK: - Middle click, end to end

    private static var seen: [CGEventType] = []

    /// Three simulated fingers and a real click event through the real event
    /// tap. Only the fingers are made up.
    private static func middleClick() {
        guard AXIsProcessTrusted() else {
            note("middle click end to end: skipped, this Mac has not allowed it")
            return
        }
        let service = MiddleClickService.shared
        service.sync(enabled: true, tapFingers: 3, paused: false)
        service.pretendPad(1)
        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .otherMouseDown, .otherMouseUp]
        // Behind Pawpad's own tap, so it sees what every other app would.
        guard let port = CGEvent.tapCreate(
            tap: .cgAnnotatedSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: types.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue },
            callback: { _, type, event, _ in
                SelfTest.seen.append(type)
                return Unmanaged.passUnretained(event)
            }, userInfo: nil) else {
            note("middle click end to end: skipped, no listening tap")
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        wait(0.3)

        expect(click(fingers: 1) == [.leftMouseDown, .leftMouseUp], "a one-finger click stays a click")
        expect(click(fingers: 3) == [.otherMouseDown, .otherMouseUp], "a three-finger click becomes a middle click")
        wait(0.4)
        seen = []
        touch(3, frames: 8)
        touch(0, frames: 1)
        wait(0.3)
        expect(seen == [.otherMouseDown, .otherMouseUp], "a three-finger tap becomes a middle click")
        wait(0.4)
        service.sync(enabled: false, tapFingers: 3, paused: false)
        expect(click(fingers: 3) == [.leftMouseDown, .leftMouseUp], "switched off, three fingers click normally")
        CGEvent.tapEnable(tap: port, enable: false)
    }

    private static func click(fingers: Int) -> [CGEventType] {
        seen = []
        touch(fingers, frames: 10)
        let screen = CGDisplayBounds(CGMainDisplayID())
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: type,
                    mouseCursorPosition: CGPoint(x: screen.midX, y: screen.midY), mouseButton: .left)?.post(tap: .cghidEventTap)
            wait(0.05)
        }
        wait(0.2)
        // The press used this touch up, so lifting is not a tap as well.
        touch(0, frames: 1)
        wait(0.1)
        return seen
    }

    private static func touch(_ count: Int, frames: Int) {
        let shape = count == 0 ? nil : TouchFrame.Shape(x: 0.5, y: 0.5, spread: 0.1)
        for _ in 0..<frames {
            TouchReader.onFrame?(1, TouchFrame(count: count, contacts: [], shape: shape))
            wait(0.008)
        }
    }

    // MARK: - Pictures

    @MainActor
    private static func pictures(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApp.finishLaunching()
        let preferences = examplePreferences()
        for scheme in [NSAppearance.Name.aqua, .darkAqua] {
            NSApp.appearance = NSAppearance(named: scheme)
            let suffix = scheme == .aqua ? "light" : "dark"
            save(WelcomeView(openSettings: {}, done: {}), "welcome-\(suffix)", title: "Welcome to Pawpad", in: folder)
            for tab in SettingsTab.allCases {
                save(SettingsView(preferences: preferences, tab: tab).frame(height: 760), "settings-\(tab.rawValue)-\(suffix)",
                     title: "Pawpad Settings", resizable: true, in: folder)
            }
        }
        for dimmed in [false, true] {
            let paw = Brand.menuBarPaw(dimmed: dimmed)
            expect(isDrawn(paw), dimmed ? "the paused paw is drawn" : "the menu bar paw is drawn")
            save(Image(nsImage: paw).resizable().frame(width: 180, height: 180).padding(20),
                 dimmed ? "menubar-paused" : "menubar", in: folder)
        }
        save(NoticeView(text: "The shortcut “Morning” didn’t run", symbol: "exclamationmark.triangle"), "notice", in: folder)
    }

    /// A few tricks to look at, kept apart from the ones this Mac really uses.
    private static func examplePreferences() -> Preferences {
        let name = "com.lorenzespinosa.pawpad.selftest"
        guard let defaults = UserDefaults(suiteName: name) else { return .shared }
        defer { defaults.removePersistentDomain(forName: name) }
        var edges = TrackpadEdgeSettings()
        edges.sections = [
            TrackpadSection.topLeft.rawValue: TrickAction(kind: .missionControl),
            TrackpadSection.topRight.rawValue: TrickAction(kind: .mute),
            TrackpadSection.bottomLeft.rawValue: TrickAction(kind: .playPause),
            TrackpadSection.bottomRight.rawValue: TrickAction(kind: .shortcut, target: "Good morning"),
        ]
        defaults.set(edges.encoded(), forKey: "edges")
        return Preferences(defaults: defaults)
    }

    /// The paw at menu bar size: something in the middle of the pad, and
    /// nothing in the slit below it or in the corner.
    private static func isDrawn(_ paw: NSImage) -> Bool {
        let side = 72
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return false }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        paw.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        func ink(_ x: Double, _ y: Double) -> Double {
            Double(bitmap.colorAt(x: Int((x - 62) / 900 * Double(side)), y: Int((y - 62) / 900 * Double(side)))?.alphaComponent ?? 0)
        }
        return ink(512, 560) > 0.3 && ink(396, 214) > 0.3 && ink(512, 722) < 0.1 && ink(80, 80) < 0.1
    }

    /// Like `wait`, but handles events too, which is how the app becomes the
    /// active one and its windows get their colors.
    @MainActor
    private static func settle(_ seconds: Double) {
        let end = Date(timeIntervalSinceNow: seconds)
        while let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) {
            NSApp.sendEvent(event)
        }
    }

    /// Draws a view in a window of its own, at twice its size so it stays
    /// sharp on a Retina display. A framed picture has the title bar too.
    @MainActor
    private static func save(_ view: some View, _ name: String, title: String? = nil, resizable: Bool = false,
                             in folder: URL) {
        // The window's own background is not part of its view's picture.
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = PictureWindow(contentRect: NSRect(origin: NSPoint(x: 60, y: 60), size: host.fittingSize),
                                   styleMask: resizable ? [.titled, .closable, .miniaturizable, .resizable] : [.titled, .closable],
                                   backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = title ?? ""
        window.contentView = host
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        settle(0.3)
        // A text field would otherwise show its words selected.
        window.makeFirstResponder(nil)
        settle(0.2)
        defer { window.orderOut(nil) }
        let drawn: NSView = title == nil ? host : host.superview ?? host
        let size = drawn.bounds.size
        guard let picture = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            expect(false, "drew \(name)")
            return
        }
        picture.size = size
        drawn.cacheDisplay(in: drawn.bounds, to: picture)
        let data = picture.representation(using: .png, properties: [:])
        expect(data != nil && (try? data?.write(to: folder.appendingPathComponent("\(name).png"))) != nil, "drew \(name)")
    }
}

/// Looks like the window in use on a Retina display, whatever the Mac that
/// draws it has.
private final class PictureWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var backingScaleFactor: CGFloat { 2 }
}
