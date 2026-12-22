// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import PawpadCore
import SwiftUI

/// The pad as the recognizer sees it, with the fingers on it.
struct TrackpadDrawing: View {
    @ObservedObject var preferences: Preferences
    /// Choosing a section on the drawing, or nil where it is only shown.
    var selected: Binding<TrackpadSection>?
    var onSelect: () -> Void = {}

    @ObservedObject private var display = TouchDisplay.shared
    @ObservedObject private var service = TrackpadEdgeService.shared
    @Environment(\.colorScheme) private var scheme

    private var settings: TrackpadEdgeSettings { preferences.edges }
    private var map: TrackpadEdgeMap { TrackpadEdgeMap(settings: settings, surface: display.surface) }
    private var accent: Color { Brand.accent(scheme) }

    var body: some View {
        GeometryReader { space in
            let outline = RoundedRectangle(cornerRadius: 16, style: .continuous)
            ZStack(alignment: .topLeading) {
                outline.fill(scheme == .dark ? Color.white.opacity(0.06) : .white)
                ForEach(TrackpadSlider.allCases) { slider in
                    if settings.level(for: slider) != .nothing { sliderArea(slider, in: space.size) }
                }
                if settings.sectionsOn {
                    ForEach(TrackpadSection.allCases) { section in sectionArea(section, in: space.size) }
                }
                ForEach(display.contacts) { contact in
                    Circle()
                        .fill(contact.isPalm ? Color.secondary : accent)
                        .opacity(contact.pressed ? 0.85 : 0.3)
                        .frame(width: contact.isPalm ? 34 : 20, height: contact.isPalm ? 34 : 20)
                        .position(x: contact.x * space.size.width, y: (1 - contact.y) * space.size.height)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(outline)
            .overlay { outline.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1) }
        }
        .aspectRatio(display.surface.width / display.surface.height, contentMode: .fit)
    }

    private func sliderArea(_ slider: TrackpadSlider, in size: CGSize) -> some View {
        let frame = frame(of: map.area(of: slider), in: size)
        return Rectangle()
            .fill(accent.opacity(service.liveSlider == slider ? 0.55 : 0.18))
            .overlay {
                Image(systemName: settings.level(for: slider).symbolName())
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
            .accessibilityHidden(true)
    }

    private func sectionArea(_ section: TrackpadSection, in size: CGSize) -> some View {
        let frame = frame(of: map.area(of: section), in: size)
        let action = settings.action(for: section)
        let isSelected = selected?.wrappedValue == section
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            selected?.wrappedValue = section
            onSelect()
        } label: {
            shape
                .fill(scheme == .dark ? Color(white: 0.24) : Color(white: 0.93))
                .opacity(action.isRunnable ? 1 : 0.35)
                .overlay {
                    shape.strokeBorder(isSelected ? accent : Color.primary.opacity(0.3),
                                       style: StrokeStyle(lineWidth: isSelected ? 2 : 1,
                                                          dash: action.isRunnable ? [] : [3, 3]))
                }
                .overlay {
                    if action.isRunnable {
                        Image(systemName: action.kind.symbolName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(selected == nil)
        .help("\(section.title): \(action.kind.title)")
        .accessibilityLabel(section.title)
        .accessibilityValue(action.kind.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .frame(width: max(frame.width - 4, 1), height: max(frame.height - 4, 1))
        .position(x: frame.midX, y: frame.midY)
    }

    /// The map counts up from the bottom, SwiftUI down from the top.
    private func frame(of area: TrackpadEdgeMap.Area, in size: CGSize) -> CGRect {
        CGRect(x: area.minX * size.width, y: (1 - area.maxY) * size.height,
               width: (area.maxX - area.minX) * size.width, height: (area.maxY - area.minY) * size.height)
    }
}
