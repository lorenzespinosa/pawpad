// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import CoreAudio
import AudioToolbox
import Foundation

/// The volume and mute switch of whatever output macOS is using.
enum SystemVolume {
    private static let writer = LatestValueWriter<Double>(label: "Pawpad.volume")

    /// Nil when this output has no volume a Mac can change, such as many
    /// monitors over HDMI.
    static var level: Double? {
        guard let device = defaultOutput else { return nil }
        for selector in volumeSelectors where isSettable(device, selector) {
            var volume: Float32 = 0
            if read(device, selector, &volume, scope: kAudioObjectPropertyScopeOutput) { return Double(volume) }
        }
        return nil
    }

    static func setLevel(_ value: Double) {
        writer.write(value) { newest in
            guard let device = defaultOutput else { return }
            let level = min(max(newest, 0), 1)
            for selector in volumeSelectors where isSettable(device, selector) {
                var volume = Float32(level)
                var address = address(selector, kAudioObjectPropertyScopeOutput)
                if AudioObjectSetPropertyData(device, &address, 0, nil,
                                              UInt32(MemoryLayout<Float32>.size), &volume) == noErr { break }
            }
            // Mute is a switch of its own. It follows the level as it does for
            // the volume keys: a level is heard, and none at all is silent.
            setMuted(level < 0.005, on: device)
        }
    }

    /// Nil when this output has no mute switch.
    static var isMuted: Bool? {
        guard let device = defaultOutput else { return nil }
        for element in muteElements {
            var value: UInt32 = 0
            if read(device, kAudioDevicePropertyMute, &value, scope: kAudioObjectPropertyScopeOutput,
                    element: element) { return value != 0 }
        }
        return nil
    }

    /// The new state, or nil when nothing could be changed.
    static func toggleMute() -> Bool? {
        guard let device = defaultOutput, let muted = isMuted, setMuted(!muted, on: device) else { return nil }
        return !muted
    }

    /// The switch can sit on the device as a whole or on each channel,
    /// depending on the driver.
    private static let muteElements: [AudioObjectPropertyElement] = [kAudioObjectPropertyElementMain, 1, 2]
    private static let volumeSelectors: [AudioObjectPropertySelector] = [
        kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyVolumeScalar,
    ]

    @discardableResult
    private static func setMuted(_ muted: Bool, on device: AudioObjectID) -> Bool {
        var changed = false
        for element in muteElements where isSettable(device, kAudioDevicePropertyMute, element: element) {
            var value: UInt32 = muted ? 1 : 0
            var address = address(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, element)
            if AudioObjectSetPropertyData(device, &address, 0, nil,
                                          UInt32(MemoryLayout<UInt32>.size), &value) == noErr { changed = true }
        }
        return changed
    }

    private static var defaultOutput: AudioObjectID? {
        var device = AudioObjectID(0)
        guard read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, &device),
              device != 0 else { return nil }
        return device
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope,
                                _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    private static func isSettable(_ device: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                   element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> Bool {
        var address = address(selector, kAudioObjectPropertyScopeOutput, element)
        var settable = DarwinBoolean(false)
        return AudioObjectHasProperty(device, &address)
            && AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
    }

    private static func read<Value>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                    _ value: inout Value,
                                    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                                    element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> Bool {
        var address = address(selector, scope, element)
        guard AudioObjectHasProperty(object, &address) else { return false }
        var size = UInt32(MemoryLayout<Value>.size)
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0) == noErr
        }
    }
}
