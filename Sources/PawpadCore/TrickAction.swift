// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// What a trick does. Every kind of trick picks from this one list.
package struct TrickAction: Codable, Equatable {
    package enum Kind: String, Codable, CaseIterable, Identifiable {
        case none, mute, playPause, missionControl, showDesktop, controlCenter
        case shortcut, command, app
        package var id: String { rawValue }

        /// Whether it needs a name, a command or an app before it can run.
        package var needsTarget: Bool { self == .shortcut || self == .command || self == .app }
    }

    package var kind: Kind
    /// The shortcut's name, the command, or the app's path.
    package var target: String

    package init(kind: Kind = .none, target: String = "") {
        self.kind = kind
        self.target = target
    }

    package var trimmedTarget: String { target.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// An action still missing its target stays in Settings but claims no taps.
    package var isRunnable: Bool {
        guard kind != .none else { return false }
        return !kind.needsTarget || !trimmedTarget.isEmpty
    }
}
