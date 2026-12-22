// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import CoreGraphics
import Foundation

/// The brightness of the Mac's own display. DisplayServices is private and
/// resolved at runtime, so a macOS without it only loses this slider.
enum BuiltInDisplay {
    private typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (UInt32, Float) -> Int32

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let readLevel: Get? = symbol("DisplayServicesGetBrightness")
    private static let writeLevel: Set? = symbol("DisplayServicesSetBrightness")
    private static let writer = LatestValueWriter<Double>(label: "Pawpad.brightness")

    static var isSupported: Bool { readLevel != nil && writeLevel != nil }

    /// Nil on a Mac without a display of its own, or with its lid closed.
    static var brightness: Double? {
        var value: Float = -1
        guard let id, readLevel?(id, &value) == 0, value.isFinite, (0...1).contains(value) else { return nil }
        return Double(value)
    }

    static func setBrightness(_ value: Double) {
        writer.write(value) { newest in
            guard let id else { return }
            _ = writeLevel?(id, Float(min(max(newest, 0), 1)))
        }
    }

    private static var id: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    private static func symbol<T>(_ name: String) -> T? {
        guard let library, let pointer = dlsym(library, name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}

/// Writes a level away from the main thread and skips the ones a newer level
/// already replaced: a slide reports far faster than some hardware answers.
final class LatestValueWriter<Value> {
    private let queue: DispatchQueue
    private let lock = NSLock()
    private var pending: Value?

    init(label: String) { queue = DispatchQueue(label: label, qos: .userInteractive) }

    func write(_ value: Value, _ apply: @escaping (Value) -> Void) {
        let schedules = lock.withLock { () -> Bool in
            defer { pending = value }
            return pending == nil
        }
        guard schedules else { return }
        queue.async { [self] in
            let newest = lock.withLock { () -> Value? in
                defer { pending = nil }
                return pending
            }
            if let newest { apply(newest) }
        }
    }
}
