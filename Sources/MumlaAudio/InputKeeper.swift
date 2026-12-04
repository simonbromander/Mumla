// Instant Mic: keeps an AirPods input warm with a silent IOProc.
//
// Adapted from Airband (https://github.com/kaedendev/airband), Copyright (c) 2026 Kaeden Murphy,
// used under the MIT License. The full license text is in BluetoothStereoHFP.swift and
// THIRD_PARTY_NOTICES.md.

#if os(macOS)
import CoreAudio
import Foundation

public protocol InputKeeping: AnyObject {
    var isHolding: Bool { get }
    /// Called on a background queue when the held device disappears; the hold is already released.
    var onDeviceDied: (@Sendable (AudioDeviceID) -> Void)? { get set }
    @discardableResult func startHolding(inputDevice: AudioDeviceID) -> Bool
    func stopHolding()
}

/// Attaches a no-op IOProc to the input device with every input and output stream disabled through
/// `kAudioDevicePropertyIOProcStreamUsage`, so the transport stays up without pulling audio.
public final class InputKeeper: InputKeeping, @unchecked Sendable {
    private let lock = NSLock()
    private let listenerQueue = DispatchQueue(label: "com.mumla.input-keeper", qos: .utility)
    private var heldDevice: AudioDeviceID = 0
    private var ioProcID: AudioDeviceIOProcID?
    private var aliveListener: AudioObjectPropertyListenerBlock?

    public var onDeviceDied: (@Sendable (AudioDeviceID) -> Void)?

    public init() {}
    deinit { stopHolding() }

    public var isHolding: Bool {
        lock.lock(); defer { lock.unlock() }
        return ioProcID != nil && heldDevice != 0
    }

    @discardableResult
    public func startHolding(inputDevice: AudioDeviceID) -> Bool {
        lock.lock()
        if heldDevice == inputDevice, ioProcID != nil { lock.unlock(); return true }
        lock.unlock()
        stopHolding()
        guard inputDevice != 0 else { return false }

        var procID: AudioDeviceIOProcID?
        guard AudioDeviceCreateIOProcIDWithBlock(&procID, inputDevice, nil, { _, _, _, _, _ in
            // Intentional no-op: all streams are disabled through IOProcStreamUsage.
        }) == noErr, let procID else { return false }

        guard disableAllStreams(inputDevice, procID, scope: kAudioDevicePropertyScopeInput),
              disableAllStreams(inputDevice, procID, scope: kAudioDevicePropertyScopeOutput),
              AudioDeviceStart(inputDevice, procID) == noErr else {
            _ = AudioDeviceDestroyIOProcID(inputDevice, procID)
            return false
        }

        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceIsAlive,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self, !CoreAudioBluetoothHardware.shared.isAlive(inputDevice) else { return }
            self.stopHolding()
            self.onDeviceDied?(inputDevice)
        }
        let registered = AudioObjectAddPropertyListenerBlock(inputDevice, &address, listenerQueue, listener) == noErr

        lock.lock()
        heldDevice = inputDevice
        ioProcID = procID
        aliveListener = registered ? listener : nil
        lock.unlock()
        return true
    }

    public func stopHolding() {
        lock.lock()
        let device = heldDevice, procID = ioProcID, listener = aliveListener
        heldDevice = 0; ioProcID = nil; aliveListener = nil
        lock.unlock()

        if let listener {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceIsAlive,
                                                     mScope: kAudioObjectPropertyScopeGlobal,
                                                     mElement: kAudioObjectPropertyElementMain)
            _ = AudioObjectRemovePropertyListenerBlock(device, &address, listenerQueue, listener)
        }
        if let procID, device != 0 {
            _ = AudioDeviceStop(device, procID)
            _ = AudioDeviceDestroyIOProcID(device, procID)
        }
    }

    private func disableAllStreams(_ device: AudioDeviceID, _ procID: AudioDeviceIOProcID,
                                   scope: AudioObjectPropertyScope) -> Bool {
        var streams = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: scope,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        // A scope without a streams property has nothing to disable.
        guard AudioObjectGetPropertyDataSize(device, &streams, 0, nil, &size) == noErr else { return true }
        let count = Int(size) / MemoryLayout<AudioStreamID>.size
        guard count > 0 else { return true }

        // AudioHardwareIOProcStreamUsage: mIOProc (pointer), mNumberStreams (UInt32), mStreamIsOn[N] (UInt32).
        let header = MemoryLayout<UnsafeMutableRawPointer>.size + MemoryLayout<UInt32>.size
        let total = header + count * MemoryLayout<UInt32>.size
        let raw = UnsafeMutableRawPointer.allocate(byteCount: total,
                                                   alignment: MemoryLayout<UnsafeMutableRawPointer>.alignment)
        defer { raw.deallocate() }
        raw.initializeMemory(as: UInt8.self, repeating: 0, count: total)
        raw.storeBytes(of: procID, toByteOffset: 0, as: AudioDeviceIOProcID.self)
        raw.storeBytes(of: UInt32(count), toByteOffset: MemoryLayout<UnsafeMutableRawPointer>.size, as: UInt32.self)

        var usage = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyIOProcStreamUsage, mScope: scope,
                                               mElement: kAudioObjectPropertyElementMain)
        return AudioObjectSetPropertyData(device, &usage, 0, nil, UInt32(total), raw) == noErr
    }
}
#endif
