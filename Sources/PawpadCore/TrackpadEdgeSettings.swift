// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// The two sliders. In the top layout, leading is the left half of the edge.
package enum TrackpadSlider: String, Codable, CaseIterable, Identifiable {
    case leading, trailing
    package var id: String { rawValue }
}

package enum TrackpadSliderLayout: String, Codable, CaseIterable, Identifiable {
    case sides, top
    package var id: String { rawValue }
}

package enum TrackpadLevel: String, Codable, CaseIterable, Identifiable {
    case brightness, volume, keyboardLight, nothing
    package var id: String { rawValue }
}

/// Sections that answer a double tap.
package enum TrackpadSection: String, Codable, CaseIterable, Identifiable {
    case topLeft, topMiddle, topRight, bottomLeft, bottomMiddle, bottomRight
    package var id: String { rawValue }

    package var isTop: Bool { self == .topLeft || self == .topMiddle || self == .topRight }
}

package enum TrackpadLevelStep: String, Codable, CaseIterable, Identifiable {
    case smooth, quarter, key
    package var id: String { rawValue }

    /// Stops between silent and full.
    package var count: Int {
        switch self {
        case .smooth: return 100
        case .quarter: return 64
        case .key: return 16
        }
    }
}

package enum TrackpadHaptics: String, Codable, CaseIterable, Identifiable {
    case off, light, medium, strong
    package var id: String { rawValue }
}

/// Everything about the edges and sections, saved as one JSON value. Each
/// field is read on its own, so one unreadable choice never resets the others.
package struct TrackpadEdgeSettings: Codable, Equatable {
    /// The two parts switch on and off on their own.
    package var slidersOn = true
    package var sectionsOn = true

    package var layout = TrackpadSliderLayout.sides
    package var leading = TrackpadLevel.brightness
    package var trailing = TrackpadLevel.volume
    /// How much of a side edge, from the bottom, a slide may start on.
    package var reach = 1.0
    /// Strip thickness as a share of the surface's width.
    package var thickness = 0.08
    package var sensitivity = 1.25
    package var step = TrackpadLevelStep.smooth
    package var fineWithModifiers = true
    package var haptics = TrackpadHaptics.medium
    package var showsBar = true
    package var ignoresTyping = true
    package var needsModifier = false
    package var holdsPointer = true
    package var holdsScrolling = true
    /// Off until chosen: ordinary pointing often starts near the bottom.
    package var trackSwipe = false
    package var trackSwipeReversed = false
    package var controlCenterSwipe = false
    package var sections: [String: TrickAction] = [
        TrackpadSection.topRight.rawValue: TrickAction(kind: .mute),
    ]

    package static let reaches = [1.0, 0.75, 0.5, 0.25]
    package static let thicknessRange = 0.04...0.16
    package static let sensitivityRange = 0.5...3.0

    package init() {}

    package init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) {
            if let saved = try? box.decode(T.self, forKey: key) { value = saved }
        }
        read(.slidersOn, &slidersOn)
        read(.sectionsOn, &sectionsOn)
        read(.layout, &layout)
        read(.leading, &leading)
        read(.trailing, &trailing)
        read(.reach, &reach)
        read(.thickness, &thickness)
        read(.sensitivity, &sensitivity)
        read(.step, &step)
        read(.fineWithModifiers, &fineWithModifiers)
        read(.haptics, &haptics)
        read(.showsBar, &showsBar)
        read(.ignoresTyping, &ignoresTyping)
        read(.needsModifier, &needsModifier)
        read(.holdsPointer, &holdsPointer)
        read(.holdsScrolling, &holdsScrolling)
        read(.trackSwipe, &trackSwipe)
        read(.trackSwipeReversed, &trackSwipeReversed)
        read(.controlCenterSwipe, &controlCenterSwipe)
        // One action written by a newer version must not drop its neighbours.
        if let saved = try? box.decode([String: Lenient<TrickAction>].self, forKey: .sections) {
            sections = saved.compactMapValues(\.value)
        }
        reach = Self.reaches.min { abs($0 - reach) < abs($1 - reach) } ?? 1
        thickness = Self.clamp(thickness, to: Self.thicknessRange, fallback: 0.08)
        sensitivity = Self.clamp(sensitivity, to: Self.sensitivityRange, fallback: 1.25)
    }

    package static func decode(_ data: Data?) -> TrackpadEdgeSettings {
        guard let data else { return TrackpadEdgeSettings() }
        return (try? JSONDecoder().decode(TrackpadEdgeSettings.self, from: data)) ?? TrackpadEdgeSettings()
    }

    package func encoded() -> Data? { try? JSONEncoder().encode(self) }

    /// Whether any part of the edges is in use.
    package var wantsTouches: Bool { slidersOn || sectionsOn || trackSwipe || controlCenterSwipe }

    /// What a slider changes. A slider that is switched off changes nothing.
    package func level(for slider: TrackpadSlider) -> TrackpadLevel {
        guard slidersOn else { return .nothing }
        return slider == .leading ? leading : trailing
    }

    package func action(for section: TrackpadSection) -> TrickAction {
        sections[section.rawValue] ?? TrickAction()
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    private struct Lenient<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }
}
