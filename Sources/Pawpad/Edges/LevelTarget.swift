// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation
import PawpadCore

/// What one slide is changing, settled when it begins. Main thread only.
enum LevelTarget: Equatable {
    case brightness, volume, keyboardLight

    /// The target for a level and where it stands now; nil when this Mac has
    /// nothing to change.
    static func current(for level: TrackpadLevel) -> (target: LevelTarget, value: Double)? {
        switch level {
        case .nothing: return nil
        case .brightness: return BuiltInDisplay.brightness.map { (.brightness, $0) }
        case .volume: return SystemVolume.level.map { (.volume, $0) }
        case .keyboardLight: return KeyboardLight.shared?.level.map { (.keyboardLight, $0) }
        }
    }

    func apply(_ value: Double) {
        switch self {
        case .brightness: BuiltInDisplay.setBrightness(value)
        case .volume: SystemVolume.setLevel(value)
        case .keyboardLight: KeyboardLight.shared?.setLevel(value)
        }
    }
}

extension TrackpadLevel {
    var title: String {
        switch self {
        case .brightness: return "Brightness"
        case .volume: return "Volume"
        case .keyboardLight: return "Keyboard light"
        case .nothing: return "Nothing"
        }
    }

    func symbolName(at level: Double = 1) -> String {
        switch self {
        case .brightness: return "sun.max.fill"
        case .volume: return level > 0 ? "speaker.wave.2.fill" : "speaker.slash.fill"
        case .keyboardLight: return "light.max"
        case .nothing: return "minus"
        }
    }
}
