// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import AppKit
import Foundation
import IOKit
import PawpadCore

/// Contact frames from every trackpad, through MultitouchSupport. The framework
/// is private and loaded at runtime: a macOS without one of the calls leaves
/// Pawpad without gestures instead of crashing.
///
/// There is one reader for the whole app. It runs while anything needs it, and
/// every feature is handed the same frame. Main thread only, except `onFrame`.
final class TouchReader {
    static let shared = TouchReader()

    struct Pad {
        /// Identifies the pad in a frame callback.
        let key: UInt
        /// The hardware's own id, which haptics are addressed by.
        let deviceID: UInt64
        let surface: TrackpadSurface
    }

    enum Client: Hashable { case edges, middleClick, drawing }

    /// Runs on the framework's thread for every frame. Set once at launch,
    /// before the first start, and never changed: that thread may be reading it.
    static var onFrame: ((UInt, TouchFrame) -> Void)?
    /// Runs on the main thread whenever the set of pads was rebuilt, before
    /// their first frame.
    static var onPadsChanged: (() -> Void)?

    private(set) var pads: [Pad] = []
    private var clients: Set<Client> = []
    /// Owns the device objects the callbacks are registered on.
    private var list: CFArray?
    private var running = false
    private var observers: [NSObjectProtocol] = []
    private var hotplugPort: IONotificationPortRef?
    private var hotplugIterators: [io_iterator_t] = []
    private var restart: DispatchWorkItem?

    private init() {}

    static var isSupported: Bool { MultitouchBridge.isComplete }

    /// The reader starts with the first client and stops with the last, so one
    /// feature going off never takes the touches away from another.
    func set(_ client: Client, wants touches: Bool) {
        if touches { clients.insert(client) } else { clients.remove(client) }
        if clients.isEmpty { stop() } else { start() }
    }

    private func start() {
        guard !running, MultitouchBridge.isComplete else { return }
        running = true
        open()
        observe()
    }

    private func stop() {
        guard running else { return }
        running = false
        restart?.cancel()
        restart = nil
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers = []
        for iterator in hotplugIterators { IOObjectRelease(iterator) }
        hotplugIterators = []
        if let hotplugPort { IONotificationPortDestroy(hotplugPort) }
        hotplugPort = nil
        close()
        Self.onPadsChanged?()
    }

    private func open() {
        if let devices = MultitouchBridge.createList?()?.takeRetainedValue() {
            list = devices
            for index in 0..<CFArrayGetCount(devices) {
                guard let raw = CFArrayGetValueAtIndex(devices, index) else { continue }
                let device = UnsafeMutableRawPointer(mutating: raw)
                var width: Int32 = 0
                var height: Int32 = 0
                _ = MultitouchBridge.surface?(device, &width, &height)
                // Reported in hundredths of a millimetre.
                var surface = TrackpadSurface.typical
                if width > 0, height > 0 {
                    surface = TrackpadSurface(width: Double(width) / 100, height: Double(height) / 100)
                }
                guard surface.width >= TrackpadSurface.narrowestTrackpad else { continue }
                var identifier: UInt64 = 0
                _ = MultitouchBridge.deviceID?(device, &identifier)
                pads.append(Pad(key: UInt(bitPattern: device), deviceID: identifier, surface: surface))
            }
        }
        // The services have to know the pads before their first frame arrives.
        Self.onPadsChanged?()
        for pad in pads {
            guard let device = UnsafeMutableRawPointer(bitPattern: pad.key) else { continue }
            MultitouchBridge.register?(device, touchReaderFrame)
            MultitouchBridge.start?(device, 0)
        }
    }

    private func close() {
        for pad in pads {
            guard let device = UnsafeMutableRawPointer(bitPattern: pad.key) else { continue }
            MultitouchBridge.unregister?(device, touchReaderFrame)
            MultitouchBridge.stop?(device)
        }
        pads = []
        list = nil
    }

    /// Pads come and go with sleep, Bluetooth and cables, in bursts.
    private func scheduleRestart() {
        restart?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.running else { return }
            self.close()
            self.open()
        }
        restart = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func observe() {
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                self?.scheduleRestart()
            })
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        IONotificationPortSetDispatchQueue(port, DispatchQueue.main)
        hotplugPort = port
        for notification in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let result = IOServiceAddMatchingNotification(
                port, notification, IOServiceMatching("AppleMultitouchDevice"),
                { context, iterator in
                    TouchReader.drain(iterator)
                    guard let context else { return }
                    Unmanaged<TouchReader>.fromOpaque(context).takeUnretainedValue().scheduleRestart()
                },
                Unmanaged.passUnretained(self).toOpaque(), &iterator)
            guard result == KERN_SUCCESS else { continue }
            // Reading what is already there is what arms the notification.
            Self.drain(iterator)
            hotplugIterators.append(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let entry = IOIteratorNext(iterator), entry != 0 { IOObjectRelease(entry) }
    }
}

private func touchReaderFrame(_ device: UnsafeMutableRawPointer?, _ touches: UnsafeMutableRawPointer?,
                              _ count: Int32, _ timestamp: Double, _ frame: Int32) -> Int32 {
    if let device {
        TouchReader.onFrame?(UInt(bitPattern: device), TouchFrame(records: touches, count: Int(count)))
    }
    return 0
}

enum MultitouchBridge {
    typealias Frame = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32,
                                      Double, Int32) -> Int32
    typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    typealias Callback = @convention(c) (UnsafeMutableRawPointer, Frame) -> Void
    typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void
    typealias Surface = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>,
                                        UnsafeMutablePointer<Int32>) -> Int32
    typealias DeviceID = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
    typealias CreateActuator = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    typealias Actuator = @convention(c) (CFTypeRef) -> Int32
    typealias Actuate = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)

    static let createList: CreateList? = symbol("MTDeviceCreateList")
    static let register: Callback? = symbol("MTRegisterContactFrameCallback")
    static let unregister: Callback? = symbol("MTUnregisterContactFrameCallback")
    static let start: Start? = symbol("MTDeviceStart")
    static let stop: Stop? = symbol("MTDeviceStop")
    static let surface: Surface? = symbol("MTDeviceGetSensorSurfaceDimensions")
    static let deviceID: DeviceID? = symbol("MTDeviceGetDeviceID")
    static let createActuator: CreateActuator? = symbol("MTActuatorCreateFromDeviceID")
    static let openActuator: Actuator? = symbol("MTActuatorOpen")
    static let closeActuator: Actuator? = symbol("MTActuatorClose")
    static let actuate: Actuate? = symbol("MTActuatorActuate")

    static var isComplete: Bool {
        createList != nil && register != nil && unregister != nil && start != nil && stop != nil
    }

    private static func symbol<T>(_ name: String) -> T? {
        guard let library, let pointer = dlsym(library, name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}
