// swift-tools-version:5.9
// SPDX-License-Identifier: GPL-3.0-or-later

import PackageDescription

// The core holds everything that decides, and needs nothing from macOS, so its
// tests also run on Linux. The app itself only builds on a Mac.
var targets: [Target] = [
    .target(name: "PawpadCore"),
    // Command Line Tools come without XCTest, so the tests are a small program.
    .executableTarget(name: "PawpadTests", dependencies: ["PawpadCore"], path: "Tests/PawpadTests"),
]

#if os(macOS)
targets.append(.executableTarget(name: "Pawpad", dependencies: ["PawpadCore"]))
#endif

let package = Package(name: "Pawpad", platforms: [.macOS(.v14)], targets: targets)
