// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import SwiftUI

/// A short line near the bottom of the screen for something worth knowing,
/// such as a trick that could not run. Main thread only.
enum Notice {
    private static var panel: NSPanel?
    private static var dismissal: DispatchWorkItem?

    static func show(_ text: String, symbol: String) {
        dismissal?.cancel()
        let host = NSHostingView(rootView: NoticeView(text: text, symbol: symbol))
        let size = host.fittingSize
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = host
        let pointer = NSEvent.mouseLocation
        let screen = (NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main)?
            .visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        panel.setFrame(NSRect(x: screen.midX - size.width / 2, y: screen.minY + 48,
                              width: size.width, height: size.height), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])

        let work = DispatchWorkItem { self.panel?.orderOut(nil) }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    private static func makePanel() -> NSPanel {
        let panel = OverlayPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        return panel
    }
}

struct NoticeView: View {
    let text: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(Brand.rose)
            Text(text).lineLimit(2)
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(Brand.paper)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Brand.ink, in: Capsule())
        .fixedSize()
        .padding(8)
    }
}
