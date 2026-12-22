// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import PawpadCore

/// Ticks felt under the finger. AppKit's performer only answers the active
/// app, so the pad's own actuator is asked first. Main thread only.
final class TrackpadTicker {
    private typealias Bridge = MultitouchBridge
    private var actuators: [UInt64: CFTypeRef] = [:]
    private var lastTick = 0.0

    func tick(_ strength: TrackpadHaptics, on deviceID: UInt64) {
        let now = ProcessInfo.processInfo.systemUptime
        // Faster than this the ticks blur into a buzz.
        guard strength != .off, now - lastTick >= 0.02 else { return }
        lastTick = now
        play(Self.waveform(strength), on: deviceID)
    }

    /// A firm one for something that happened once.
    func thump(_ strength: TrackpadHaptics, on deviceID: UInt64) {
        guard strength != .off else { return }
        play(Self.waveform(.strong), on: deviceID)
    }

    func stop() {
        for actuator in actuators.values { _ = Bridge.closeActuator?(actuator) }
        actuators = [:]
    }

    private static func waveform(_ strength: TrackpadHaptics) -> Int32 {
        switch strength {
        case .off, .light: return 3
        case .medium: return 4
        case .strong: return 6
        }
    }

    private func play(_ waveform: Int32, on deviceID: UInt64) {
        for _ in 0..<2 {
            guard let actuator = actuator(for: deviceID) else { break }
            if Bridge.actuate?(actuator, waveform, 0, 0, 0) == KERN_SUCCESS { return }
            // A pad that slept invalidates its actuator; one fresh try.
            _ = Bridge.closeActuator?(actuator)
            actuators[deviceID] = nil
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    private func actuator(for deviceID: UInt64) -> CFTypeRef? {
        if let open = actuators[deviceID] { return open }
        guard deviceID != 0, Bridge.actuate != nil,
              let created = Bridge.createActuator?(deviceID)?.takeRetainedValue(),
              Bridge.openActuator?(created) == KERN_SUCCESS else { return nil }
        actuators[deviceID] = created
        return created
    }
}
