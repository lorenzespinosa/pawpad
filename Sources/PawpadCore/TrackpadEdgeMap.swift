// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// Where the sliders and sections sit. The recognizer and the drawing in
/// Settings both ask here, so what is drawn is what answers.
package struct TrackpadEdgeMap: Equatable {
    package struct Area: Equatable {
        package var minX, minY, maxX, maxY: Double
        package func contains(_ x: Double, _ y: Double) -> Bool {
            x >= minX && x <= maxX && y >= minY && y <= maxY
        }
    }

    package var settings: TrackpadEdgeSettings
    package var surface: TrackpadSurface

    package init(settings: TrackpadEdgeSettings, surface: TrackpadSurface) {
        self.settings = settings
        self.surface = surface
    }

    static let cornerSide = 16.0
    static let middleWidth = 42.0
    static let middleDepth = 13.0
    /// Kept clear between the two halves of the top edge.
    static let topGap = 22.0
    static let trackStripDepth = 9.0
    static let pullStripDepth = 9.0

    package func area(of slider: TrackpadSlider) -> Area {
        switch settings.layout {
        case .sides:
            return slider == .leading
                ? Area(minX: 0, minY: 0, maxX: settings.thickness, maxY: settings.reach)
                : Area(minX: 1 - settings.thickness, minY: 0, maxX: 1, maxY: settings.reach)
        case .top:
            let depth = min(settings.thickness * surface.width / surface.height, 0.3)
            let gap = Self.topGap / surface.width / 2
            return slider == .leading
                ? Area(minX: 0, minY: 1 - depth, maxX: 0.5 - gap, maxY: 1)
                : Area(minX: 0.5 + gap, minY: 1 - depth, maxX: 1, maxY: 1)
        }
    }

    package func area(of section: TrackpadSection) -> Area {
        let cornerX = Self.cornerSide / surface.width
        let cornerY = Self.cornerSide / surface.height
        let depth = Self.middleDepth / surface.height
        let half = Self.middleWidth / surface.width / 2
        let low = section.isTop ? 1 - cornerY : 0
        let high = section.isTop ? 1 : cornerY
        switch section {
        case .topLeft, .bottomLeft: return Area(minX: 0, minY: low, maxX: cornerX, maxY: high)
        case .topRight, .bottomRight: return Area(minX: 1 - cornerX, minY: low, maxX: 1, maxY: high)
        case .topMiddle: return Area(minX: 0.5 - half, minY: 1 - depth, maxX: 0.5 + half, maxY: 1)
        case .bottomMiddle: return Area(minX: 0.5 - half, minY: 0, maxX: 0.5 + half, maxY: depth)
        }
    }

    package func slider(at x: Double, _ y: Double) -> TrackpadSlider? {
        TrackpadSlider.allCases.first {
            settings.level(for: $0) != .nothing && area(of: $0).contains(x, y)
        }
    }

    package func section(at x: Double, _ y: Double) -> TrackpadSection? {
        guard settings.sectionsOn else { return nil }
        return TrackpadSection.allCases.first {
            settings.action(for: $0).isRunnable && area(of: $0).contains(x, y)
        }
    }

    package func inTrackStrip(_ y: Double) -> Bool {
        settings.trackSwipe && y * surface.height <= Self.trackStripDepth
    }

    package func inPullStrip(_ y: Double) -> Bool {
        settings.controlCenterSwipe && (1 - y) * surface.height <= Self.pullStripDepth
    }
}
