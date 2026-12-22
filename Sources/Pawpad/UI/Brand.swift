// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import SwiftUI

enum Brand {
    static let rose = Color(red: 0xff / 255, green: 0x7a / 255, blue: 0x97 / 255)
    static let berry = Color(red: 0xc4 / 255, green: 0x2c / 255, blue: 0x52 / 255)
    static let ink = Color(red: 0x14 / 255, green: 0x18 / 255, blue: 0x1b / 255)
    static let paper = Color(red: 0xf6 / 255, green: 0xf7 / 255, blue: 0xf8 / 255)

    /// Berry reads on light windows and rose on dark ones.
    static func accent(_ scheme: ColorScheme) -> Color { scheme == .dark ? rose : berry }

    static let tagline = "Teach your trackpad new tricks."
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    /// The paw from brand/menubar.svg, drawn so it is sharp at any size. A
    /// template, so the menu bar colors it; dimmed while Pawpad is paused.
    static func menuBarPaw(dimmed: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            // The drawing's own coordinates: 900 wide, starting at 62.
            context.scaleBy(x: rect.width / 900, y: rect.height / 900)
            context.translateBy(x: -62, y: -62)
            context.setAlpha(dimmed ? 0.4 : 1)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.setFillColor(.black)
            for (x, y, width, height, degrees) in [(214.0, 330.0, 62.0, 82.0, -22.0), (396, 214, 68, 92, -7),
                                                   (628, 214, 68, 92, 7), (810, 330, 62, 82, 22)] {
                context.saveGState()
                context.translateBy(x: x, y: y)
                context.rotate(by: degrees * .pi / 180)
                context.fillEllipse(in: CGRect(x: -width, y: -height, width: width * 2, height: height * 2))
                context.restoreGState()
            }
            context.addPath(CGPath(roundedRect: CGRect(x: 222, y: 410, width: 580, height: 420),
                                   cornerWidth: 120, cornerHeight: 120, transform: nil))
            context.fillPath()
            context.setBlendMode(.clear)
            context.addPath(CGPath(roundedRect: CGRect(x: 282, y: 700, width: 460, height: 44),
                                   cornerWidth: 22, cornerHeight: 22, transform: nil))
            context.fillPath()
            context.endTransparencyLayer()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = dimmed ? "Pawpad, paused" : "Pawpad"
        return image
    }
}
