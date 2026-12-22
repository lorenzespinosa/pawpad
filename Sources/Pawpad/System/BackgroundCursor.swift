// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import CoreGraphics
import Foundation

/// The window server ignores cursor changes from an app in the background, and
/// Pawpad always is one. This connection property lifts that while a slide
/// hides the pointer. Resolved at runtime, so a macOS that drops it leaves the
/// pointer visible instead of failing.
enum BackgroundCursor {
    private typealias ConnectionID = UInt32
    private typealias SetPropertyFunction =
        @convention(c) (ConnectionID, ConnectionID, CFString, CFTypeRef) -> CGError

    private static func symbol(_ name: String) -> UnsafeMutableRawPointer? {
        dlsym(UnsafeMutableRawPointer(bitPattern: -2) /* RTLD_DEFAULT */, name)
    }

    private static let connection: ConnectionID = {
        typealias Function = @convention(c) () -> ConnectionID
        guard let symbol = symbol("CGSMainConnectionID") else { return 0 }
        return unsafeBitCast(symbol, to: Function.self)()
    }()

    private static let setProperty: SetPropertyFunction? = {
        guard let symbol = symbol("CGSSetConnectionProperty") else { return nil }
        return unsafeBitCast(symbol, to: SetPropertyFunction.self)
    }()

    static func setAllowed(_ allowed: Bool) {
        guard connection != 0, let setProperty else { return }
        _ = setProperty(connection, connection, "SetsCursorInBackground" as CFString,
                        allowed ? kCFBooleanTrue : kCFBooleanFalse)
    }
}
