// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// One finger (or palm) in a contact frame. Positions are fractions of the
/// surface with the origin at its bottom left.
package struct TrackpadContact: Equatable, Identifiable {
    package var id: Int32
    package var x: Double
    package var y: Double
    /// Firmly down. A contact the sensor still sees but no longer feels is
    /// kept without being followed, since it often comes straight back.
    package var pressed: Bool
    /// Long axis of the contact ellipse, and how much of the sensor it covers.
    package var length: Double
    package var weight: Double

    package init(id: Int32, x: Double, y: Double, pressed: Bool = true, length: Double = 0, weight: Double = 0) {
        self.id = id
        self.x = x
        self.y = y
        self.pressed = pressed
        self.length = length
        self.weight = weight
    }

    /// Measured on one MacBook: fingertips reach 11 and a thumb 12. A resting
    /// palm passes 20, and the edge of a typing one is usually 14 or more.
    package static let palmLength = 14.0
    package static let palmWeight = 2.4

    package var isPalm: Bool { length >= Self.palmLength || weight >= Self.palmWeight }
}

/// The surface in millimetres, so a gesture takes the same travel on every pad.
package struct TrackpadSurface: Equatable {
    package var width: Double
    package var height: Double

    package init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// Used when a pad does not report its size.
    package static let typical = TrackpadSurface(width: 156, height: 98)
    /// Touch mice report through the same framework. Every trackpad is wider.
    package static let narrowestTrackpad = 90.0
}

/// Everything one frame says, read once for every feature.
package struct TouchFrame: Equatable {
    /// Every record in the frame, whatever its state. Middle click counts
    /// fingers this way: a finger about to lift still belongs to the press.
    package var count: Int
    /// The touches on the surface, or nil when the layout could not be read.
    package var contacts: [TrackpadContact]?
    /// Where all the records are together, and how far apart. Nil when a
    /// position could not be read or nothing touches the pad.
    package var shape: Shape?

    package struct Shape: Equatable {
        package var x: Double
        package var y: Double
        /// Mean distance from the center. It is what tells a still tap from a
        /// pinch, whose center barely moves.
        package var spread: Double

        package init(x: Double, y: Double, spread: Double) {
            self.x = x
            self.y = y
            self.spread = spread
        }
    }

    package init(count: Int, contacts: [TrackpadContact]?, shape: Shape?) {
        self.count = count
        self.contacts = contacts
        self.shape = shape
    }

    /// Bytes from one touch record to the next.
    package static let stride = 96
    /// More than this is a layout that moved, not a hand.
    package static let mostTouches = 32

    /// Reads the framework's touch records. Only a few fields of each are used,
    /// and a value outside its range means the layout moved: the contacts are
    /// then dropped instead of guessed, and only the count is kept.
    package init(records: UnsafeRawPointer?, count: Int) {
        self.init(count: max(count, 0), contacts: nil, shape: nil)
        guard count > 0 else {
            contacts = []
            return
        }
        guard let records, count <= Self.mostTouches else { return }

        var points: [(x: Double, y: Double)] = []
        var found: [TrackpadContact] = []
        points.reserveCapacity(count)
        found.reserveCapacity(count)
        var readable = true
        for index in 0..<count {
            let record = records.advanced(by: index * Self.stride)
            let x = record.loadUnaligned(fromByteOffset: 32, as: Float.self)
            let y = record.loadUnaligned(fromByteOffset: 36, as: Float.self)
            guard x.isFinite, y.isFinite, (-0.2...1.2).contains(x), (-0.2...1.2).contains(y) else { return }
            points.append((Double(x), Double(y)))

            let state = record.loadUnaligned(fromByteOffset: 20, as: Int32.self)
            let weight = record.loadUnaligned(fromByteOffset: 48, as: Float.self)
            let length = record.loadUnaligned(fromByteOffset: 60, as: Float.self)
            guard (0...7).contains(state), weight.isFinite, length.isFinite else {
                readable = false
                continue
            }
            // 0 and 7 are off the surface; 3 and 4 are landing and pressed.
            guard state != 0, state != 7 else { continue }
            found.append(TrackpadContact(id: record.loadUnaligned(fromByteOffset: 16, as: Int32.self),
                                         x: Double(x), y: Double(y), pressed: state == 3 || state == 4,
                                         length: Double(length), weight: Double(weight)))
        }
        if readable { contacts = found }

        let share = 1 / Double(points.count)
        let centerX = points.reduce(0) { $0 + $1.x } * share
        let centerY = points.reduce(0) { $0 + $1.y } * share
        let spread = points.reduce(0) { sum, point in
            let dx = point.x - centerX, dy = point.y - centerY
            return sum + (dx * dx + dy * dy).squareRoot()
        } * share
        shape = Shape(x: centerX, y: centerY, spread: spread)
    }
}
