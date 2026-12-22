// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import Foundation
import PawpadCore

/// The one place that reads the framework's records, for every feature.
enum TouchFrameTests {
    struct Record {
        var id: Int32 = 1
        var state: Int32 = 4
        var x: Float = 0.5
        var y: Float = 0.5
        var weight: Float = 1
        var length: Float = 9
    }

    static func frame(_ records: [Record], count: Int? = nil) -> TouchFrame {
        var bytes = [UInt8](repeating: 0xEE, count: max(records.count, 1) * TouchFrame.stride)
        bytes.withUnsafeMutableBytes { buffer in
            for (index, record) in records.enumerated() {
                let base = index * TouchFrame.stride
                buffer.storeBytes(of: record.id, toByteOffset: base + 16, as: Int32.self)
                buffer.storeBytes(of: record.state, toByteOffset: base + 20, as: Int32.self)
                buffer.storeBytes(of: record.x, toByteOffset: base + 32, as: Float.self)
                buffer.storeBytes(of: record.y, toByteOffset: base + 36, as: Float.self)
                buffer.storeBytes(of: record.weight, toByteOffset: base + 48, as: Float.self)
                buffer.storeBytes(of: record.length, toByteOffset: base + 60, as: Float.self)
            }
        }
        return bytes.withUnsafeBytes { TouchFrame(records: $0.baseAddress, count: count ?? records.count) }
    }

    static func run(_ suite: TestSuite) {
        let one = frame([Record(id: 7, state: 4, x: 0.25, y: 0.75, weight: 1.5, length: 10)])
        suite.expect(one.count == 1 && one.contacts == [TrackpadContact(id: 7, x: 0.25, y: 0.75, pressed: true,
                                                                        length: 10, weight: 1.5)],
                     "a touch keeps its id, place and size")

        let mixed = frame([Record(id: 1, state: 4), Record(id: 2, state: 2), Record(id: 3, state: 7),
                           Record(id: 4, state: 0)])
        suite.expect(mixed.count == 4 && mixed.contacts?.map(\.id) == [1, 2]
                     && mixed.contacts?.map(\.pressed) == [true, false],
                     "the count keeps every record, the contacts only what is on the surface")

        let three = frame([Record(x: 0.4, y: 0.5), Record(x: 0.5, y: 0.5), Record(x: 0.6, y: 0.5)])
        suite.expect(three.shape != nil, "three fingers have a shape")
        suite.expectClose(three.shape?.x ?? -1, 0.5, "its center", tol: 0.001)
        suite.expectClose(three.shape?.spread ?? -1, 0.0667, "its spread", tol: 0.001)

        let empty = TouchFrame(records: nil, count: 0)
        suite.expect(empty.count == 0 && empty.contacts == [] && empty.shape == nil, "an empty pad is an empty frame")

        for (name, bad) in [("a position far outside the pad", Record(x: 40)), ("a position that is no number", Record(y: .nan))] {
            let frame = frame([Record(), bad, Record()])
            suite.expect(frame.count == 3 && frame.contacts == nil && frame.shape == nil,
                         "\(name) drops the contacts and keeps the count")
        }
        let state = frame([Record(state: 99), Record(), Record()])
        suite.expect(state.contacts == nil && state.shape != nil, "an unknown state drops the contacts, not the places")
        let many = frame([Record()], count: 500)
        suite.expect(many.count == 500 && many.contacts == nil && many.shape == nil,
                     "an impossible number of touches is never read")
        suite.expect(TouchFrame(records: nil, count: 3).contacts == nil, "touches without records are not invented")

        suite.expect(!TrackpadContact(id: 1, x: 0, y: 0, length: 12.2, weight: 1.86).isPalm
                     && TrackpadContact(id: 1, x: 0, y: 0, length: 14).isPalm
                     && TrackpadContact(id: 1, x: 0, y: 0, length: 9, weight: 2.4).isPalm,
                     "the palm limits sit between a thumb and a typing palm")
    }
}
