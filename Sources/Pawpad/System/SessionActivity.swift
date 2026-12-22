// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import CoreGraphics

/// Whether this login session is the one on screen, for the services that own
/// an event tap.
///
/// Fast user switching leaves this process running in a session that is no
/// longer front-most, and an event tap created there keeps its place in the
/// chain: the window server still routes events through a process that cannot
/// answer, waits out the tap timeout on every one, and the account actually in
/// use gets the stall. The tap goes back on the way out and is rebuilt from the
/// preferences on the way in.
final class SessionActivity {
    static let shared = SessionActivity()

    /// Written on the main thread and read from the tap callbacks the pointer
    /// thread serves, so it answers under `lock`.
    var isActive: Bool { lock.withLock { active } }

    /// Runs on the main thread on every change.
    var onChange: (() -> Void)?

    private let lock = NSLock()
    private var active = false
    private var observers: [NSObjectProtocol] = []

    private init() {
        let center = NSWorkspace.shared.notificationCenter
        observers = [
            center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification,
                               object: nil, queue: .main) { [weak self] _ in self?.update(false) },
            center.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification,
                               object: nil, queue: .main) { [weak self] _ in self?.update(true) },
        ]
        active = Self.isOnConsole(CGSessionCopyCurrentDictionary() as? [String: Any])
    }

    /// Anything unreadable counts as on screen: a session that already is on
    /// screen gets no notification, so a mistaken "off" would never end.
    private static func isOnConsole(_ session: [String: Any]?) -> Bool {
        (session?[kCGSessionOnConsoleKey as String] as? NSNumber)?.boolValue ?? true
    }

    private func update(_ isActive: Bool) {
        let changed = lock.withLock { () -> Bool in
            guard isActive != active else { return false }
            active = isActive
            return true
        }
        if changed { onChange?() }
    }
}
