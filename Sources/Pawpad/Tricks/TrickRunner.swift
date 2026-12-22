// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import ApplicationServices
import PawpadCore

/// Runs what a trick was given. Main thread only. Whatever cannot be done says
/// so on screen instead of doing nothing.
enum TrickRunner {
    static func run(_ action: TrickAction) {
        guard action.isRunnable else { return }
        let target = action.trimmedTarget
        switch action.kind {
        case .none: break
        case .mute: toggleMute()
        case .playPause: press(mediaKey: 16)
        case .missionControl: overview([])
        // The argument the Dock's own Show Desktop passes.
        case .showDesktop: overview(["1"])
        case .controlCenter: openControlCenter()
        case .shortcut:
            launch("/usr/bin/shortcuts", ["run", target], failure: "The shortcut “\(target)” didn’t run")
        case .command:
            launch("/bin/zsh", ["-lc", action.target], failure: "The command failed")
        case .app: open(target)
        }
    }

    static func changeTrack(forward: Bool) { press(mediaKey: forward ? 17 : 18) }

    /// Globe-C, the system's own shortcut. It opens and closes it, in full
    /// screen as well. The Globe key has to go down as a key of its own: the
    /// system ignores a C that only carries its flag.
    static func openControlCenter() {
        guard canPressKeys() else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        let globe: CGKeyCode = 63
        let c: CGKeyCode = 8
        for (key, down, flags) in [(globe, true, CGEventFlags.maskSecondaryFn), (c, true, .maskSecondaryFn),
                                   (c, false, .maskSecondaryFn), (globe, false, [])] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    private static func toggleMute() {
        guard let muted = SystemVolume.toggleMute() else {
            Notice.show("This sound output can’t be muted", symbol: "speaker.slash")
            return
        }
        let settings = Preferences.shared.edges
        guard settings.showsBar else { return }
        let side: TrackpadSlider = settings.level(for: .leading) == .volume ? .leading : .trailing
        SideBar.show(.volume, level: SystemVolume.level ?? 0, slider: side, muted: muted)
    }

    /// Posts the aux-button pair the physical media keys produce, so whatever
    /// player owns the media keys reacts as if the key was pressed. 16 is
    /// play, 17 next and 18 previous.
    private static func press(mediaKey: Int) {
        guard canPressKeys() else { return }
        for (flags, state) in [(UInt(0xA00), 0xA), (UInt(0xB00), 0xB)] {
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero,
                                           modifierFlags: NSEvent.ModifierFlags(rawValue: flags),
                                           timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: 0, context: nil, subtype: 8,
                                           data1: mediaKey << 16 | state << 8, data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    private static func canPressKeys() -> Bool {
        if AXIsProcessTrusted() { return true }
        Notice.show("Pawpad needs \(Permission.shared.name) for this", symbol: "hand.raised")
        return false
    }

    /// Opened by the system: macOS kills it when an app runs it directly.
    private static func overview(_ arguments: [String]) {
        launch("/usr/bin/open", ["-b", "com.apple.exposelauncher"] + (arguments.isEmpty ? [] : ["--args"] + arguments),
               failure: "macOS didn’t open Mission Control")
    }

    private static func open(_ path: String) {
        let url = URL(fileURLWithPath: path)
        let name = url.deletingPathExtension().lastPathComponent
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard error != nil else { return }
            DispatchQueue.main.async { Notice.show("\(name) didn’t open", symbol: "app.dashed") }
        }
    }

    /// The person's own command may run for as long as it likes, so nothing
    /// waits for it. Only a failure says anything.
    private static func launch(_ path: String, _ arguments: [String], failure: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { finished in
            guard finished.terminationStatus != 0 else { return }
            DispatchQueue.main.async { Notice.show(failure, symbol: "exclamationmark.triangle") }
        }
        do { try process.run() } catch { Notice.show(failure, symbol: "exclamationmark.triangle") }
    }
}
