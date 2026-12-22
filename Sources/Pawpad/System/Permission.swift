// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import ApplicationServices
import PawpadCore

/// The one permission Pawpad asks for. Middle click, keeping pages still and
/// pressing keys need it; the sliders themselves do not.
final class Permission: ObservableObject {
    static let shared = Permission()

    @Published private(set) var isGranted = AXIsProcessTrusted()

    /// Runs on the main thread when the answer changed.
    var onChange: (() -> Void)?

    /// What this macOS calls it.
    let name = PermissionName.current(ProcessInfo.processInfo.operatingSystemVersion)

    private var timer: Timer?
    private var asked = false

    private init() {}

    /// Follows the switch in System Settings both ways. A tap has to go the
    /// moment the permission does, or clicks would wait on it.
    func startWatching() {
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main) { [weak self] _ in
                // The notice can arrive a moment before the new answer does.
                for delay in [0.0, 0.3, 1.0] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self?.refresh() }
                }
            }
        refresh()
    }

    func refresh() {
        let granted = AXIsProcessTrusted()
        if granted {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
        }
        guard granted != isGranted else { return }
        isGranted = granted
        onChange?()
    }

    /// The system's own question is what puts Pawpad in the list, and it has a
    /// button to the right pane. After that the pane is opened directly.
    func request() {
        guard !asked else { openSettings(); return }
        asked = true
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    func openSettings() {
        guard let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(pane)
    }
}
