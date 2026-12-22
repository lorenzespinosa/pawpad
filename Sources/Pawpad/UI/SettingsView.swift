// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import PawpadCore
import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case sliders, sections, middleClick, swipes, general
    var id: String { rawValue }

    var title: String {
        switch self {
        case .sliders: return "Sliders"
        case .sections: return "Double-tap"
        case .middleClick: return "Middle click"
        case .swipes: return "Swipes"
        case .general: return "General"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var preferences: Preferences
    @State var tab = SettingsTab.sliders
    @State private var section = TrackpadSection.topRight

    @ObservedObject private var permission = Permission.shared
    @ObservedObject private var display = TouchDisplay.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                if !permission.isGranted { permissionNote }
                TrackpadDrawing(preferences: preferences, selected: $section) { tab = .sections }
                    .frame(width: 340)
                if display.padMissing {
                    Text("No trackpad found. Pawpad starts by itself when one is connected.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Picker("Settings", selection: $tab) {
                    ForEach(SettingsTab.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding([.horizontal, .top], 20)
            Form {
                switch tab {
                case .sliders: SliderSettings(edges: $preferences.edges)
                case .sections: SectionSettings(edges: $preferences.edges, selected: $section)
                case .middleClick: MiddleClickSettings(preferences: preferences)
                case .swipes: SwipeSettings(edges: $preferences.edges)
                case .general: GeneralSettings(edges: $preferences.edges)
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 540)
        .frame(minHeight: 620)
        .tint(Brand.accent(scheme))
    }

    private var permissionNote: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").foregroundStyle(Brand.accent(scheme))
            Text("Allow Pawpad under \(permission.name). Until then middle click is off, and pages scroll while you slide.")
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Allow…") { permission.request() }
        }
        .padding(12)
        .background(Brand.accent(scheme).opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Sliders

private struct SliderSettings: View {
    @Binding var edges: TrackpadEdgeSettings

    var body: some View {
        Section {
            Toggle("Sliders", isOn: $edges.slidersOn)
            if edges.slidersOn {
                Picker("Position", selection: $edges.layout) {
                    Text("Side edges").tag(TrackpadSliderLayout.sides)
                    Text("Top edge").tag(TrackpadSliderLayout.top)
                }
                level(edges.layout == .sides ? "Left edge" : "Top edge, left half", $edges.leading)
                level(edges.layout == .sides ? "Right edge" : "Top edge, right half", $edges.trailing)
            }
        } footer: {
            Text("Slide a finger along the edge. Brightness changes the built-in display.")
                .foregroundStyle(.secondary)
        }
        if edges.slidersOn {
            Section("Feel") {
                if edges.layout == .sides {
                    Picker("Where a slide can start", selection: $edges.reach) {
                        ForEach(TrackpadEdgeSettings.reaches, id: \.self) { reach in
                            Text(reach == 1 ? "Whole edge" : "Bottom \(Int(reach * 100))%").tag(reach)
                        }
                    }
                }
                Slider(value: $edges.thickness, in: TrackpadEdgeSettings.thicknessRange) { Text("Edge width") }
                Slider(value: $edges.sensitivity, in: TrackpadEdgeSettings.sensitivityRange) { Text("Sensitivity") }
                Picker("Steps", selection: $edges.step) {
                    Text("Smooth").tag(TrackpadLevelStep.smooth)
                    Text("Quarter steps").tag(TrackpadLevelStep.quarter)
                    Text("Same as the keys").tag(TrackpadLevelStep.key)
                }
                Toggle("Hold ⇧⌥ for finer steps", isOn: $edges.fineWithModifiers)
                Toggle("Show a bar at the side of the screen", isOn: $edges.showsBar)
            }
            Section("While sliding") {
                Toggle("Keep the pointer still", isOn: $edges.holdsPointer)
                Toggle("Keep pages from scrolling", isOn: $edges.holdsScrolling)
            }
        }
    }

    private func level(_ title: String, _ level: Binding<TrackpadLevel>) -> some View {
        Picker(title, selection: level) {
            ForEach(TrackpadLevel.allCases) { Text($0.title).tag($0) }
        }
    }
}

// MARK: - Double-tap sections

private struct SectionSettings: View {
    @Binding var edges: TrackpadEdgeSettings
    @Binding var selected: TrackpadSection

    var body: some View {
        Section {
            Toggle("Double-tap sections", isOn: $edges.sectionsOn)
        } footer: {
            Text("Tap a corner or the middle of the top or bottom edge twice. A tap in a section with an action no longer clicks.")
                .foregroundStyle(.secondary)
        }
        if edges.sectionsOn {
            Section {
                ForEach(TrackpadSection.allCases) { section in
                    ActionRow(title: section.title, isSelected: section == selected, action: action(for: section)) {
                        selected = section
                    }
                }
            }
        }
    }

    private func action(for section: TrackpadSection) -> Binding<TrickAction> {
        Binding(get: { edges.action(for: section) },
                set: { edges.sections[section.rawValue] = $0.kind == .none ? nil : $0 })
    }
}

/// One trick: what it runs, and the target that action needs.
struct ActionRow: View {
    let title: String
    let isSelected: Bool
    @Binding var action: TrickAction
    let select: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Picker(selection: kind) {
                    ForEach(TrickAction.Kind.allCases) { Text($0.title).tag($0) }
                } label: {
                    Text(title).fontWeight(isSelected ? .semibold : .regular)
                }
                Button("Try it") { TrickRunner.run(action) }
                    .disabled(!action.isRunnable)
                    .accessibilityLabel("Try \(title)")
            }
            target
        }
    }

    /// A new kind starts with an empty target, never the last one's.
    private var kind: Binding<TrickAction.Kind> {
        Binding(get: { action.kind }, set: { kind in
            guard kind != action.kind else { return }
            select()
            action = TrickAction(kind: kind)
            if kind == .app { chooseApp() }
        })
    }

    @ViewBuilder
    private var target: some View {
        switch action.kind {
        case .shortcut:
            HStack {
                TextField("Shortcut", text: $action.target, prompt: Text("Name of the shortcut"))
                    .labelsHidden()
                ShortcutMenu { action.target = $0 }
            }
        case .command:
            TextField("Command", text: $action.target, prompt: Text(verbatim: "say done"))
                .labelsHidden()
                .font(.system(.body, design: .monospaced))
            Text("Runs in zsh with your own rights.").font(.caption).foregroundStyle(.secondary)
        case .app:
            Button(action.isRunnable ? appName : "Choose an app…") { chooseApp() }
        default: EmptyView()
        }
    }

    private var appName: String { FileManager.default.displayName(atPath: action.target) }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.prompt = "Choose"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            action = TrickAction(kind: .app, target: url.path)
        }
    }
}

/// The names in the Shortcuts app, read when this appears.
private struct ShortcutMenu: View {
    let choose: (String) -> Void
    @State private var names: [String] = []

    var body: some View {
        Menu("Choose") {
            ForEach(names, id: \.self) { name in Button(name) { choose(name) } }
        }
        .fixedSize()
        .disabled(names.isEmpty)
        .task { names = await Self.names() }
    }

    private static func names() async -> [String] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
                process.arguments = ["list"]
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                guard (try? process.run()) != nil else { continuation.resume(returning: []); return }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                let lines = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
                continuation.resume(returning: Array(Set(lines)).sorted {
                    $0.localizedStandardCompare($1) == .orderedAscending
                })
            }
        }
    }
}

// MARK: - Middle click

private struct MiddleClickSettings: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject private var service = MiddleClickService.shared

    private var fingers: String { service.systemDragGesture ? "four" : "three" }

    var body: some View {
        Section {
            Toggle("Middle click", isOn: $preferences.middleClick)
            if preferences.middleClick {
                Picker("Also with a light tap", selection: $preferences.tapFingers) {
                    Text("Off").tag(0)
                    Text("Three fingers").tag(3)
                    Text("Four fingers").tag(4)
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Press the trackpad with \(fingers) fingers to middle-click.")
                if service.systemDragGesture {
                    Text("Three-finger drag is on in macOS, so three fingers belong to it.")
                    if preferences.tapFingers == 3 {
                        Text("A three-finger tap can’t work while it is on. Choose four fingers.")
                    }
                }
            }
            .foregroundStyle(.secondary)
        }
        .onAppear { service.refreshDragGesture() }
    }
}

// MARK: - Swipes

private struct SwipeSettings: View {
    @Binding var edges: TrackpadEdgeSettings

    var body: some View {
        Section {
            Toggle("Swipe the bottom edge to change track", isOn: $edges.trackSwipe)
            if edges.trackSwipe {
                Toggle("Reverse the direction", isOn: $edges.trackSwipeReversed)
            }
        }
        Section {
            Toggle("Swipe down from the top edge with two fingers to open Control Center",
                   isOn: $edges.controlCenterSwipe)
        }
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @Binding var edges: TrackpadEdgeSettings
    @ObservedObject private var permission = Permission.shared
    @ObservedObject private var login = LoginItem.shared

    var body: some View {
        Section {
            Toggle("Open Pawpad at login", isOn: Binding(get: { login.isOn }, set: { login.set($0) }))
            if login.needsApproval {
                LabeledContent("macOS is waiting for you to allow it") {
                    Button("Open Login Items…") { login.openSettings() }
                }
            }
            if let problem = login.problem { Text(problem).foregroundStyle(.secondary) }
            LabeledContent(permission.name) {
                if permission.isGranted { Text("Allowed") } else { Button("Allow…") { permission.request() } }
            }
        }
        Section("Edges and double taps") {
            Picker("Haptic feedback", selection: $edges.haptics) {
                Text("Off").tag(TrackpadHaptics.off)
                Text("Light").tag(TrackpadHaptics.light)
                Text("Medium").tag(TrackpadHaptics.medium)
                Text("Strong").tag(TrackpadHaptics.strong)
            }
            Toggle("Ignore touches while typing", isOn: $edges.ignoresTyping)
            Toggle("Only while holding fn or ⌥", isOn: $edges.needsModifier)
        }
        Section {
            LabeledContent("Version", value: Brand.version)
            Text("Free software under GPL-3.0-or-later. Middle click and the edge gestures build on Vorssaint by its contributors.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .onAppear { login.refresh() }
    }
}
