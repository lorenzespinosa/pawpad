// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import PawpadCore
import SwiftUI

/// A slim level bar on the side of the screen that matches the slider in use.
/// It owns no window until the first slide that asks for it. Main thread only.
enum SideBar {
    private static var panel: NSPanel?
    private static var host: NSHostingView<SideBarView>?
    private static var dismissal: DispatchWorkItem?
    private static let size = CGSize(width: 34, height: 220)

    static func show(_ kind: TrackpadLevel, level: Double, slider: TrackpadSlider, muted: Bool = false) {
        let content = SideBarView(kind: kind, level: level, muted: muted)
        let panel = self.panel ?? makePanel()
        self.panel = panel
        if let host { host.rootView = content } else {
            let view = NSHostingView(rootView: content)
            panel.contentView = view
            host = view
        }
        let screen = Self.pointerFrame
        let x = slider == .leading ? screen.minX + 10 : screen.maxX - size.width - 10
        panel.setFrame(NSRect(x: x, y: screen.midY - size.height / 2, width: size.width, height: size.height),
                       display: true)
        // Setting it outright also ends a fade that had begun.
        NSAnimationContext.runAnimationGroup { $0.duration = 0; panel.animator().alphaValue = 1 }
        panel.orderFrontRegardless()

        dismissal?.cancel()
        let work = DispatchWorkItem { dismiss() }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }

    private static func dismiss() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({
            $0.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            // A slide that began during the fade put it back.
            if panel.alphaValue == 0 { panel.orderOut(nil) }
        })
    }

    private static var pointerFrame: CGRect {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        return screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private static func makePanel() -> NSPanel {
        let panel = OverlayPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.sharingType = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        return panel
    }
}

private struct SideBarView: View {
    let kind: TrackpadLevel
    let level: Double
    let muted: Bool

    var body: some View {
        GeometryReader { space in
            ZStack(alignment: .bottom) {
                Capsule().fill(.regularMaterial)
                Rectangle()
                    .fill(.white.opacity(muted ? 0.35 : 0.85))
                    .frame(height: space.size.height * level)
                Image(systemName: kind.symbolName(at: muted ? 0 : level))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(level > 0.12 ? Color.black.opacity(0.6) : Color.white.opacity(0.8))
                    .padding(.bottom, 12)
            }
            .clipShape(Capsule())
        }
        .environment(\.colorScheme, .dark)
        .accessibilityHidden(true)
    }
}

/// A panel that floats over other apps' windows. AppKit describes a
/// non-activating panel as a system dialog, which tiling window managers then
/// track; the borderless overlays they leave alone are undescribed windows.
class OverlayPanel: NSPanel {
    override func accessibilitySubrole() -> NSAccessibility.Subrole? { .unknown }
}
