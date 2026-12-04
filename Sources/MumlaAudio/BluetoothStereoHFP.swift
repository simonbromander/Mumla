// Stereo HFP support for AirPods on macOS 26.
//
// Portions of this file are adapted from Airband (https://github.com/kaedendev/airband),
// Copyright (c) 2026 Kaeden Murphy.
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software
// and associated documentation files (the "Software"), to deal in the Software without
// restriction, including without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
// Software is furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all copies or
// substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
// BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
// NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
// DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

#if os(macOS)
import AudioToolbox
import CoreAudio
import Foundation

/// Private BTAudioHAL plugin properties on a Bluetooth output device. They are undocumented and
/// may change with macOS updates; every caller treats a failed read or write as "unsupported".
public enum BluetoothAudioProperty {
    /// `'shsp'`: Stereo HFP supported (UInt32 0 or 1).
    public static let stereoHFPSupported: AudioObjectPropertySelector = 0x7368_7370
    /// `'shen'`: Stereo HFP enabled (UInt32 0 or 1).
    public static let stereoHFPEnabled: AudioObjectPropertySelector = 0x7368_656E
    /// `'btfo'`: requested format, a CFDictionary `{ "kBluetoothAudioDevicePropertyFormat": UInt32 }`.
    /// 1 requests Stereo HFP, 0 returns to A2DP.
    public static let format: AudioObjectPropertySelector = 0x6274_666F
    /// `'avcp'`: current audio profile FourCC.
    public static let currentAudioProfile: AudioObjectPropertySelector = 0x6176_6370
    static let formatDictionaryKey = "kBluetoothAudioDevicePropertyFormat"
}

public enum BluetoothAudioProfile: Equatable, Sendable {
    /// `'tacl'`: A2DP, high-quality output without a microphone.
    case a2dp
    /// `'tsco'`: SCO, used by HFP and Stereo HFP while the microphone is open.
    case sco
    case other(UInt32)

    init(rawValue: UInt32) {
        switch rawValue {
        case 0x7461_636C: self = .a2dp
        case 0x7473_636F: self = .sco
        default: self = .other(rawValue)
        }
    }
}

/// The Core Audio surface the microphone router needs. Kept small so tests can use fakes.
public protocol BluetoothAudioHardware: AnyObject {
    func defaultInputDevice() -> AudioDeviceID?
    func device(forUID uid: String) -> AudioDeviceID?
    func uid(of device: AudioDeviceID) -> String?
    func isBluetooth(_ device: AudioDeviceID) -> Bool
    func isAlive(_ device: AudioDeviceID) -> Bool
    func isRunningSomewhere(_ device: AudioDeviceID) -> Bool
    /// The connected built-in microphone, if any.
    func builtInInputDevice() -> AudioDeviceID?
    /// The Bluetooth output device that owns the Stereo HFP properties for this input.
    func pairedOutput(forInput input: AudioDeviceID) -> AudioDeviceID?
    /// `shsp`, `shen`, and a settable `btfo` are all present.
    func supportsStereoHFP(_ output: AudioDeviceID) -> Bool
    func audioProfile(_ output: AudioDeviceID) -> BluetoothAudioProfile?
    @discardableResult func setStereoHFP(_ enabled: Bool, on output: AudioDeviceID) -> OSStatus
    func outputVolume(_ output: AudioDeviceID) -> Float?
    func setOutputVolume(_ volume: Float, on output: AudioDeviceID)
}

/// Whether this Mac can use Stereo HFP at all: macOS 26 or later on Apple silicon.
public struct StereoHFPEnvironment: Sendable {
    public var isSupported: Bool
    public init(isSupported: Bool) { self.isSupported = isSupported }

    public static var current: StereoHFPEnvironment {
        #if arch(arm64)
        let osSupported = ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0))
        return StereoHFPEnvironment(isSupported: osSupported)
        #else
        return StereoHFPEnvironment(isSupported: false)
        #endif
    }
}

public final class CoreAudioBluetoothHardware: BluetoothAudioHardware, @unchecked Sendable {
    public static let shared = CoreAudioBluetoothHardware()
    public init() {}

    public func defaultInputDevice() -> AudioDeviceID? {
        let id = uint32(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultInputDevice) ?? 0
        return id == 0 ? nil : id
    }

    public func device(forUID uid: String) -> AudioDeviceID? { AudioInputDevices.deviceID(forUID: uid) }

    public func uid(of device: AudioDeviceID) -> String? { string(device, kAudioDevicePropertyDeviceUID) }

    public func isBluetooth(_ device: AudioDeviceID) -> Bool {
        let transport = uint32(device, kAudioDevicePropertyTransportType)
        return transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }

    public func isAlive(_ device: AudioDeviceID) -> Bool { (uint32(device, kAudioDevicePropertyDeviceIsAlive) ?? 0) != 0 }

    public func isRunningSomewhere(_ device: AudioDeviceID) -> Bool {
        (uint32(device, kAudioDevicePropertyDeviceIsRunningSomewhere) ?? 0) != 0
    }

    public func builtInInputDevice() -> AudioDeviceID? {
        allDevices().first { device in
            uint32(device, kAudioDevicePropertyTransportType) == kAudioDeviceTransportTypeBuiltIn
                && streamCount(device, scope: kAudioDevicePropertyScopeInput) > 0
        }
    }

    public func pairedOutput(forInput input: AudioDeviceID) -> AudioDeviceID? {
        // Same lookup order as Airband, in the input-to-output direction: related devices,
        // the ":input" / ":output" UID convention, then the device itself.
        for related in relatedDevices(input) where related != input
            && isBluetooth(related) && streamCount(related, scope: kAudioDevicePropertyScopeOutput) > 0 {
            return related
        }
        if let uid = uid(of: input), uid.hasSuffix(":input"),
           let output = device(forUID: String(uid.dropLast(":input".count)) + ":output") {
            return output
        }
        return streamCount(input, scope: kAudioDevicePropertyScopeOutput) > 0 ? input : nil
    }

    public func supportsStereoHFP(_ output: AudioDeviceID) -> Bool {
        guard uint32(output, BluetoothAudioProperty.stereoHFPSupported) == 1,
              uint32(output, BluetoothAudioProperty.stereoHFPEnabled) == 1 else { return false }
        var address = Self.address(BluetoothAudioProperty.format)
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(output, &address, &settable) == noErr && settable.boolValue
    }

    public func audioProfile(_ output: AudioDeviceID) -> BluetoothAudioProfile? {
        uint32(output, BluetoothAudioProperty.currentAudioProfile).map(BluetoothAudioProfile.init(rawValue:))
    }

    @discardableResult
    public func setStereoHFP(_ enabled: Bool, on output: AudioDeviceID) -> OSStatus {
        guard output != 0 else { return kAudioHardwareBadDeviceError }
        var address = Self.address(BluetoothAudioProperty.format)
        let dictionary: CFDictionary = [
            BluetoothAudioProperty.formatDictionaryKey: NSNumber(value: UInt32(enabled ? 1 : 0))
        ] as NSDictionary
        var reference = Unmanaged.passUnretained(dictionary)
        return withExtendedLifetime(dictionary) {
            withUnsafePointer(to: &reference) { pointer in
                AudioObjectSetPropertyData(output, &address, 0, nil,
                                           UInt32(MemoryLayout<Unmanaged<CFDictionary>>.size), pointer)
            }
        }
    }

    public func outputVolume(_ output: AudioDeviceID) -> Float? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                                 mScope: kAudioDevicePropertyScopeOutput,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard output != 0, AudioHardwareServiceHasProperty(output, &address) else { return nil }
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioHardwareServiceGetPropertyData(output, &address, 0, nil, &size, &volume) == noErr ? volume : nil
    }

    public func setOutputVolume(_ volume: Float, on output: AudioDeviceID) {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                                 mScope: kAudioDevicePropertyScopeOutput,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard output != 0, AudioHardwareServiceHasProperty(output, &address) else { return }
        var value: Float32 = min(max(volume, 0), 1)
        _ = AudioHardwareServiceSetPropertyData(output, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
    }

    // MARK: Helpers

    static func address(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private func uint32(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        guard object != 0 else { return nil }
        var address = Self.address(selector)
        guard AudioObjectHasProperty(object, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        guard object != 0 else { return nil }
        var address = Self.address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private func allDevices() -> [AudioDeviceID] {
        objectList(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices)
    }

    private func relatedDevices(_ device: AudioDeviceID) -> [AudioDeviceID] {
        objectList(device, kAudioDevicePropertyRelatedDevices)
    }

    private func objectList(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioDeviceID] {
        var address = Self.address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var devices = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        let status = devices.withUnsafeMutableBytes { buffer in
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, buffer.baseAddress!)
        }
        return status == noErr ? devices : []
    }

    func streamCount(_ device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Int {
        var address = Self.address(kAudioDevicePropertyStreams, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr else { return 0 }
        return Int(size) / MemoryLayout<AudioStreamID>.size
    }
}
#endif
