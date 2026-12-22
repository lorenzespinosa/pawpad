// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit

let app = NSApplication.shared
if let index = CommandLine.arguments.firstIndex(of: "--selftest") {
    // Built and run by CI on a Mac; see build.sh.
    let pictures = CommandLine.arguments.dropFirst(index + 1).first.map { URL(fileURLWithPath: $0) }
    MainActor.assumeIsolated { SelfTest.run(picturesTo: pictures) }
}
let delegate = AppDelegate()
app.delegate = delegate
app.run()
