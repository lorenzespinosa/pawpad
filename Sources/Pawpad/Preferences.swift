// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import Foundation
import PawpadCore

/// Every choice, saved as it is made and handed to the services at once.
/// Main thread only.
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private enum Key {
        static let edges = "edges"
        static let middleClick = "middleClick"
        static let tapFingers = "middleClickTapFingers"
        static let sawWelcome = "sawWelcome"
    }

    @Published var edges: TrackpadEdgeSettings {
        didSet {
            guard edges != oldValue else { return }
            defaults.set(edges.encoded(), forKey: Key.edges)
            syncServices()
        }
    }

    @Published var middleClick: Bool {
        didSet {
            guard middleClick != oldValue else { return }
            defaults.set(middleClick, forKey: Key.middleClick)
            syncServices()
        }
    }

    /// 3 or 4 fingers tapping middle click as well, or 0 for clicks alone.
    @Published var tapFingers: Int {
        didSet {
            guard tapFingers != oldValue else { return }
            defaults.set(tapFingers, forKey: Key.tapFingers)
            syncServices()
        }
    }

    /// Not saved: a pause nobody remembers would look like a broken app after
    /// the next login.
    @Published var paused = false {
        didSet { if paused != oldValue { syncServices() } }
    }

    var sawWelcome: Bool {
        get { defaults.bool(forKey: Key.sawWelcome) }
        set { defaults.set(newValue, forKey: Key.sawWelcome) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        edges = .decode(defaults.data(forKey: Key.edges))
        middleClick = defaults.object(forKey: Key.middleClick) as? Bool ?? true
        tapFingers = MiddleClickSupport.sanitizedTapFingers(defaults.integer(forKey: Key.tapFingers))
    }

    /// Each service only looks at its own part, so one switch never reaches
    /// into the other feature.
    func syncServices() {
        TrackpadEdgeService.shared.sync(edges, paused: paused)
        MiddleClickService.shared.sync(enabled: middleClick, tapFingers: tapFingers, paused: paused)
    }
}
