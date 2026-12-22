// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import SwiftUI

/// The first-run screen: what Pawpad does, the one permission it needs, and
/// whether it opens at login.
struct WelcomeView: View {
    let openSettings: () -> Void
    let done: () -> Void

    @ObservedObject private var permission = Permission.shared
    @ObservedObject private var login = LoginItem.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 76, height: 76)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pawpad").font(.system(size: 34, weight: .heavy, design: .rounded))
                    Text(Brand.tagline).font(.title3).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                trick("arrow.up.and.down", "Slide the left edge for brightness, the right edge for volume.")
                trick("hand.tap", "Double-tap the top right corner to mute.")
                trick("computermouse", "Press with three fingers to middle-click.")
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: permission.isGranted ? "checkmark.circle.fill" : "hand.raised.fill")
                        .foregroundStyle(Brand.accent(scheme))
                    Text(permission.isGranted ? "\(permission.name) is allowed" : "Allow \(permission.name)")
                        .font(.headline)
                    Spacer()
                    if !permission.isGranted {
                        Button("Allow…") { permission.request() }.buttonStyle(.borderedProminent)
                    }
                }
                Text(permission.isGranted
                     ? "All tricks are ready."
                     : "macOS asks for this before an app may turn a click into a middle click or keep a page still. In System Settings, switch Pawpad on. Pawpad doesn’t record what you type or click.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Toggle("Open Pawpad at login", isOn: Binding(get: { login.isOn }, set: { login.set($0) }))
            HStack {
                Text("Pawpad lives in the menu bar.").foregroundStyle(.secondary)
                Spacer()
                Button("Settings…", action: openSettings)
                Button("Done", action: done).keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        .tint(Brand.accent(scheme))
    }

    private func trick(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Brand.accent(scheme))
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(text)
        }
    }
}
