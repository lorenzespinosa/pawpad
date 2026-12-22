// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import Foundation
import PawpadCore

/// The fingers on the trackpad, for the drawing in the windows. It reads
/// touches on its own, so the drawing is live even with every trick off, and
/// only while a drawing is on screen.
final class TouchDisplay: ObservableObject {
    static let shared = TouchDisplay()

    @Published private(set) var contacts: [TrackpadContact] = []
    @Published private(set) var surface = TrackpadSurface.typical
    /// No trackpad answered while a drawing asked for one.
    @Published private(set) var padMissing = false

    // Main thread only.
    private var watchers = 0

    private let lock = NSLock()
    private var watched = false
    private var lastShown = 0.0

    private init() {}

    func beginWatching() {
        watchers += 1
        guard watchers == 1 else { return }
        lock.withLock { watched = true }
        TouchReader.shared.set(.drawing, wants: true)
        padsChanged()
    }

    func endWatching() {
        watchers = max(0, watchers - 1)
        guard watchers == 0 else { return }
        lock.withLock { watched = false }
        TouchReader.shared.set(.drawing, wants: false)
        contacts = []
    }

    func padsChanged() {
        guard watchers > 0 else { return }
        contacts = []
        padMissing = TouchReader.shared.pads.isEmpty
        if let pad = TouchReader.shared.pads.first { surface = pad.surface }
    }

    /// The framework's thread. The pad reports far faster than a drawing
    /// needs, but the last finger leaving always has to reach it.
    func read(_ frame: TouchFrame) {
        guard let contacts = frame.contacts else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let shows = lock.withLock { () -> Bool in
            guard watched, now - lastShown >= 1.0 / 60 || contacts.isEmpty else { return false }
            lastShown = now
            return true
        }
        guard shows else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.watchers > 0 else { return }
            self.contacts = contacts
        }
    }
}
