// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// The backlight of the built-in keyboard. It has no public setter: the system
/// client is resolved at runtime, so a Mac without a backlight or a macOS that
/// moved it only loses this slider. Main thread only.
final class KeyboardLight {
    /// Nil when there is no backlight to change.
    static let shared = KeyboardLight()

    private typealias CopyIDs = @convention(c) (NSObject, Selector) -> Unmanaged<AnyObject>?
    private typealias IsBuiltIn = @convention(c) (NSObject, Selector, UInt64) -> ObjCBool
    private typealias Get = @convention(c) (NSObject, Selector, UInt64) -> Float
    private typealias Set = @convention(c) (NSObject, Selector, Float, Int32, Bool, UInt64) -> ObjCBool
    private typealias SuspendIdleDimming = @convention(c) (NSObject, Selector, Bool, UInt64) -> ObjCBool

    private let client: NSObject
    private let keyboard: UInt64
    private let get: Get
    private let set: Set
    private let suspendIdleDimming: SuspendIdleDimming
    private let getSelector = NSSelectorFromString("brightnessForKeyboard:")
    private let setSelector = NSSelectorFromString("setBrightness:fadeSpeed:commit:forKeyboard:")
    private let suspendSelector = NSSelectorFromString("suspendIdleDimming:forKeyboard:")

    private init?() {
        guard let framework = Bundle(path: "/System/Library/PrivateFrameworks/CoreBrightness.framework"),
              framework.load(),
              let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = type.init()
        let copySelector = NSSelectorFromString("copyKeyboardBacklightIDs")
        let builtInSelector = NSSelectorFromString("isKeyboardBuiltIn:")
        guard let copyIDs = Self.method(client, copySelector, as: CopyIDs.self),
              let isBuiltIn = Self.method(client, builtInSelector, as: IsBuiltIn.self),
              let get = Self.method(client, getSelector, as: Get.self),
              let set = Self.method(client, setSelector, as: Set.self),
              let suspend = Self.method(client, suspendSelector, as: SuspendIdleDimming.self),
              let ids = copyIDs(client, copySelector)?.takeRetainedValue() as? [NSNumber],
              let keyboard = ids.map(\.uint64Value).first(where: { isBuiltIn(client, builtInSelector, $0).boolValue })
        else { return nil }
        self.client = client
        self.keyboard = keyboard
        self.get = get
        self.set = set
        suspendIdleDimming = suspend
    }

    var level: Double? {
        let value = get(client, getSelector, keyboard)
        return (0...1).contains(value) ? Double(value) : nil
    }

    func setLevel(_ value: Double) {
        _ = suspendIdleDimming(client, suspendSelector, true, keyboard)
        _ = set(client, setSelector, Float(min(max(value, 0), 1)), 350, true, keyboard)
        _ = suspendIdleDimming(client, suspendSelector, false, keyboard)
    }

    private static func method<Function>(_ object: NSObject, _ selector: Selector, as: Function.Type) -> Function? {
        guard let type = object_getClass(object),
              let method = class_getInstanceMethod(type, selector) else { return nil }
        return unsafeBitCast(method_getImplementation(method), to: Function.self)
    }
}
