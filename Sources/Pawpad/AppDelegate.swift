// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

import AppKit
import Combine
import PawpadCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let preferences = Preferences.shared
    private var statusItem: NSStatusItem?
    private var settings: ToolWindow?
    private var welcome: ToolWindow?
    private var pauseWatch: AnyCancellable?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.mainMenu = Self.mainMenu()
        Self.connect()
        makeStatusItem()
        Permission.shared.startWatching()
        preferences.syncServices()
        if !preferences.sawWelcome { showWelcome() }
    }

    /// Opening the app again while it runs shows its settings: the icon may be
    /// hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { showSettings() }
        return false
    }

    /// Nothing may stay held or hidden once Pawpad is gone.
    func applicationWillTerminate(_ notification: Notification) {
        MiddleClickService.shared.suspend()
        TrackpadEdgeService.shared.suspend()
    }

    /// One reader hands every frame to each feature. Set before the first start.
    /// The edges come last: they may have to ask the window server something
    /// when a finger lands, and middle click's finger count must not wait on it.
    static func connect() {
        TouchReader.onFrame = { key, frame in
            MiddleClickService.shared.read(frame, from: key)
            TouchDisplay.shared.read(frame)
            TrackpadEdgeService.shared.read(frame, from: key)
        }
        TouchReader.onPadsChanged = {
            TrackpadEdgeService.shared.padsChanged()
            MiddleClickService.shared.padsChanged()
            TouchDisplay.shared.padsChanged()
        }
        Permission.shared.onChange = { Preferences.shared.syncServices() }
        SessionActivity.shared.onChange = { Preferences.shared.syncServices() }
    }

    // MARK: - Menu bar

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        pauseWatch = preferences.$paused.sink { [weak item] paused in
            item?.button?.image = Brand.menuBarPaw(dimmed: paused)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !Permission.shared.isGranted {
            menu.addItem(item("Allow \(Permission.shared.name)…", #selector(allow)))
            menu.addItem(.separator())
        }
        menu.addItem(item(preferences.paused ? "Resume Pawpad" : "Pause Pawpad", #selector(togglePause)))
        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(showSettings), key: ","))
        menu.addItem(item("Welcome to Pawpad", #selector(showWelcome)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Pawpad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func allow() { Permission.shared.request() }

    @objc private func togglePause() { preferences.paused.toggle() }

    // MARK: - Windows

    @objc func showSettings() {
        let window = settings ?? ToolWindow(title: "Pawpad Settings", resizable: true) {
            AnyView(SettingsView(preferences: Preferences.shared))
        }
        settings = window
        window.showsTouches = true
        window.show()
    }

    @objc func showWelcome() {
        preferences.sawWelcome = true
        let window = welcome ?? ToolWindow(title: "Welcome to Pawpad", resizable: false) { [weak self] in
            AnyView(WelcomeView(openSettings: { [weak self] in
                self?.welcome?.close()
                self?.showSettings()
            }, done: { [weak self] in self?.welcome?.close() }))
        }
        welcome = window
        window.show()
    }

    /// An app without a menu bar of its own still needs one for ⌘C, ⌘V and ⌘W
    /// to work in its windows.
    private static func mainMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let menu = NSMenu(title: title)
            for (title, action, key) in items { menu.addItem(withTitle: title, action: action, keyEquivalent: key) }
            let holder = NSMenuItem()
            holder.submenu = menu
            main.addItem(holder)
        }
        add("Pawpad", [("Quit Pawpad", #selector(NSApplication.terminate(_:)), "q")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"),
                     ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                     ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        add("Window", [("Close", #selector(NSWindow.performClose(_:)), "w"),
                       ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m")])
        return main
    }
}

/// A window that is built when it opens and let go when it closes. The live
/// drawing only reads touches while its window can be seen.
final class ToolWindow: NSObject, NSWindowDelegate {
    var showsTouches = false
    private let title: String
    private let resizable: Bool
    private let content: () -> AnyView
    private var window: NSWindow?
    private var watching = false

    init(title: String, resizable: Bool, content: @escaping () -> AnyView) {
        self.title = title
        self.resizable = resizable
        self.content = content
    }

    func show() {
        let window = self.window ?? make()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        updateWatching()
    }

    func close() { window?.close() }

    private func make() -> NSWindow {
        let host = NSHostingController(rootView: content())
        let window = NSWindow(contentViewController: host)
        window.title = title
        window.styleMask = resizable ? [.titled, .closable, .miniaturizable, .resizable] : [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        if resizable { window.setContentSize(NSSize(width: 540, height: 760)) }
        window.center()
        return window
    }

    private func updateWatching() {
        let wanted = showsTouches && window?.occlusionState.contains(.visible) ?? false
        guard wanted != watching else { return }
        watching = wanted
        if wanted { TouchDisplay.shared.beginWatching() } else { TouchDisplay.shared.endWatching() }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) { updateWatching() }

    func windowWillClose(_ notification: Notification) {
        window = nil
        updateWatching()
    }
}
