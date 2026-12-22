// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import PawpadCore

extension TrackpadSection {
    var title: String {
        switch self {
        case .topLeft: return "Top left"
        case .topMiddle: return "Top middle"
        case .topRight: return "Top right"
        case .bottomLeft: return "Bottom left"
        case .bottomMiddle: return "Bottom middle"
        case .bottomRight: return "Bottom right"
        }
    }
}

extension TrickAction.Kind {
    var title: String {
        switch self {
        case .none: return "Nothing"
        case .mute: return "Mute"
        case .playPause: return "Play or pause"
        case .missionControl: return "Mission Control"
        case .showDesktop: return "Show Desktop"
        case .controlCenter: return "Control Center"
        case .shortcut: return "Run a shortcut"
        case .command: return "Run a command"
        case .app: return "Open an app"
        }
    }

    var symbolName: String {
        switch self {
        case .none: return "circle.dashed"
        case .mute: return "speaker.slash.fill"
        case .playPause: return "playpause.fill"
        case .missionControl: return "rectangle.3.group"
        case .showDesktop: return "menubar.dock.rectangle"
        case .controlCenter: return "switch.2"
        case .shortcut: return "square.2.layers.3d"
        case .command: return "terminal"
        case .app: return "app"
        }
    }
}
