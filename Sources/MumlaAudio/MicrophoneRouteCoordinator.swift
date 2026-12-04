// Chooses the recording microphone and switches supported AirPods to Stereo HFP while Mumla records.
//
// The engage and release sequence is adapted from Airband (https://github.com/kaedendev/airband),
// Copyright (c) 2026 Kaeden Murphy, used under the MIT License. The full license text is in
// BluetoothStereoHFP.swift and THIRD_PARTY_NOTICES.md.

#if os(macOS)
import CoreAudio
import Foundation

public enum MicrophoneRouteKind: Equatable, Sendable {
    /// The user's pinned microphone, used as is.
    case pinned
    /// Mumla switched the AirPods to Stereo HFP and restores A2DP when recording ends.
    case stereoHFP
    /// The headset was already in HFP (for example during a call); Mumla leaves it alone.
    case alreadyHFP
    /// The default input is Bluetooth but Stereo HFP is unavailable, so the built-in microphone is used.
    case builtInFallback
    /// The system default input, which is not Bluetooth.
    case systemDefault
}

public enum StereoHFPUnavailableReason: Equatable, Sendable {
    case notBluetooth, unsupportedPlatform, unsupportedDevice, outputBusy, formatChangeFailed
}

public struct MicrophoneRoute: Equatable, Sendable {
    /// The device UID to record from, or nil for the system default.
    public let inputUID: String?
    public let kind: MicrophoneRouteKind
    public let unavailableReason: StereoHFPUnavailableReason?

    public init(inputUID: String?, kind: MicrophoneRouteKind, unavailableReason: StereoHFPUnavailableReason? = nil) {
        self.inputUID = inputUID; self.kind = kind; self.unavailableReason = unavailableReason
    }
}

public struct StereoHFPTiming: Sendable {
    public var pollInterval: TimeInterval = 0.02
    public var scoTimeout: TimeInterval = 1.5
    public var settle: TimeInterval = 0.06
    public var inputIdleTimeout: TimeInterval = 0.3
    public var a2dpTimeout: TimeInterval = 1.0
    public init() {}
    public static let standard = StereoHFPTiming()
    public static var immediate: StereoHFPTiming {
        var timing = StereoHFPTiming()
        timing.pollInterval = 0; timing.scoTimeout = 0; timing.settle = 0
        timing.inputIdleTimeout = 0; timing.a2dpTimeout = 0
        return timing
    }
}

/// Serializes every Stereo HFP transition on one queue, so a release (stop keeper, wait for input IO
/// to stop, btfo=0, wait for A2DP) always finishes before the next btfo=1.
public final class MicrophoneRouteCoordinator: @unchecked Sendable {
    /// Former hidden opt-in for Instant Mic. The app migrates it into `AppSettings.instantMicEnabled`.
    public static let legacyInstantMicDefaultsKey = "MumlaInstantMic"
    /// Output UID that Mumla switched to Stereo HFP and has not restored yet. Survives a crash.
    public static let engagedOutputDefaultsKey = "MumlaStereoHFPEngagedOutputUID"

    private struct Engagement {
        let output: AudioDeviceID
        let input: AudioDeviceID
        let savedVolume: Float?
    }

    private let hardware: BluetoothAudioHardware
    private let keeper: InputKeeping
    private let environment: StereoHFPEnvironment
    private let timing: StereoHFPTiming
    private let defaults: UserDefaults
    private let queue = DispatchQueue(label: "com.mumla.microphone-route", qos: .userInitiated)
    private let sleep: (TimeInterval) -> Void

    private let settingLock = NSLock()
    private var instantMicSetting = false

    // Confined to `queue`.
    private var engagement: Engagement?
    private var activeRecordings = 0

    public init(hardware: BluetoothAudioHardware = CoreAudioBluetoothHardware.shared,
                keeper: InputKeeping = InputKeeper(),
                environment: StereoHFPEnvironment = .current,
                timing: StereoHFPTiming = .standard,
                defaults: UserDefaults = .standard,
                sleep: @escaping (TimeInterval) -> Void = { if $0 > 0 { Thread.sleep(forTimeInterval: $0) } }) {
        self.hardware = hardware; self.keeper = keeper; self.environment = environment
        self.timing = timing; self.defaults = defaults; self.sleep = sleep
        keeper.onDeviceDied = { [weak self] device in
            self?.queue.async { self?.forget(input: device) }
        }
    }

    /// The one switch for everything here: Stereo HFP while recording and Instant Mic between recordings.
    /// Off until the app applies the user's setting.
    public var instantMicEnabled: Bool {
        settingLock.lock(); defer { settingLock.unlock() }
        return instantMicSetting
    }

    /// Takes effect at the next refresh or when the current recording ends.
    public func setInstantMicEnabled(_ enabled: Bool) {
        settingLock.lock(); instantMicSetting = enabled; settingLock.unlock()
    }

    /// Whether this Mac can use Stereo HFP and Instant Mic at all.
    public var isPlatformSupported: Bool { environment.isSupported }

    // MARK: Recording lifecycle

    /// Resolves the input and, for supported AirPods, requests Stereo HFP before capture starts.
    /// Pair every call with `end()`.
    public func begin(pinnedUID: String?) async -> MicrophoneRoute {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: self.performBegin(pinnedUID: pinnedUID)) }
        }
    }

    /// Restores A2DP once the last recording ends, unless Instant Mic keeps the AirPods warm.
    public func end() { queue.async { self.performEnd() } }

    /// Blocking variants for tests and app termination. Never call them on `queue`.
    public func beginSynchronously(pinnedUID: String?) -> MicrophoneRoute { queue.sync { performBegin(pinnedUID: pinnedUID) } }
    public func endSynchronously() { queue.sync { performEnd() } }

    /// App termination: drops the keeper and sends btfo=0 without waiting for A2DP.
    public func releaseSynchronously() {
        queue.sync {
            activeRecordings = 0
            if let engagement { release(engagement, waitForA2DP: false) }
        }
    }

    /// After a crash or force quit, return a headset Mumla left in Stereo HFP to A2DP.
    public func recoverAfterUnexpectedExit() { queue.async { self.performRecovery() } }
    public func recoverAfterUnexpectedExitSynchronously() { queue.sync { performRecovery() } }

    /// Applies the Instant Mic setting while idle: holds supported AirPods warm, or releases them.
    public func refreshInstantMic(pinnedUID: String?) { queue.async { self.performRefresh(pinnedUID: pinnedUID) } }
    public func refreshInstantMicSynchronously(pinnedUID: String?) { queue.sync { performRefresh(pinnedUID: pinnedUID) } }

    // MARK: Queue-confined work

    private enum EngageResult { case engaged, alreadyHFP, unavailable(StereoHFPUnavailableReason) }

    private func performBegin(pinnedUID: String?) -> MicrophoneRoute {
        activeRecordings += 1
        // Off (the default): behave exactly like builds before Stereo HFP. No hardware is read or
        // written, the pinned microphone or the system default input is used as is.
        guard instantMicEnabled else {
            return MicrophoneRoute(inputUID: pinnedUID, kind: pinnedUID == nil ? .systemDefault : .pinned)
        }
        let pinnedDevice = pinnedUID.flatMap(hardware.device(forUID:))
        // A pinned microphone always wins, even when it can't be resolved right now.
        if let pinnedUID, pinnedDevice == nil { return MicrophoneRoute(inputUID: pinnedUID, kind: .pinned) }
        guard let target = pinnedDevice ?? hardware.defaultInputDevice() else {
            return MicrophoneRoute(inputUID: nil, kind: .systemDefault)
        }
        let targetUID = pinnedUID ?? hardware.uid(of: target)
        switch engage(input: target) {
        case .engaged: return MicrophoneRoute(inputUID: targetUID, kind: .stereoHFP)
        case .alreadyHFP: return MicrophoneRoute(inputUID: targetUID, kind: .alreadyHFP)
        case .unavailable(let reason):
            if let pinnedUID { return MicrophoneRoute(inputUID: pinnedUID, kind: .pinned, unavailableReason: reason) }
            if hardware.isBluetooth(target), let builtIn = hardware.builtInInputDevice(), let uid = hardware.uid(of: builtIn) {
                return MicrophoneRoute(inputUID: uid, kind: .builtInFallback, unavailableReason: reason)
            }
            return MicrophoneRoute(inputUID: nil, kind: .systemDefault, unavailableReason: reason)
        }
    }

    private func performEnd() {
        activeRecordings = max(0, activeRecordings - 1)
        guard activeRecordings == 0, let engagement else { return }
        if instantMicEnabled, hardware.isAlive(engagement.output) {
            keeper.startHolding(inputDevice: engagement.input)
            return
        }
        release(engagement, waitForA2DP: true)
    }

    private func performRefresh(pinnedUID: String?) {
        guard activeRecordings == 0 else { return }
        if let engagement, !hardware.isAlive(engagement.output) { forget(input: engagement.input) }
        let target = pinnedUID.flatMap(hardware.device(forUID:)) ?? (pinnedUID == nil ? hardware.defaultInputDevice() : nil)
        if let engagement, !instantMicEnabled || engagement.input != target {
            release(engagement, waitForA2DP: true)
        }
        guard instantMicEnabled, let target else { return }
        if case .engaged = engage(input: target), let engagement { keeper.startHolding(inputDevice: engagement.input) }
    }

    private func engage(input: AudioDeviceID) -> EngageResult {
        guard hardware.isBluetooth(input) else { return .unavailable(.notBluetooth) }
        guard environment.isSupported else { return .unavailable(.unsupportedPlatform) }
        guard let output = hardware.pairedOutput(forInput: input), hardware.supportsStereoHFP(output) else {
            return .unavailable(.unsupportedDevice)
        }
        if let engagement {
            if engagement.output == output { return .engaged }
            release(engagement, waitForA2DP: true)
        }
        // BTAudioHAL ignores btfo=1 while another app already holds SCO; that format is not ours to restore.
        if hardware.audioProfile(output) == .sco { return .alreadyHFP }
        // btfo=1 while output IO runs lands in 24 kHz Low Stereo; keep A2DP and record elsewhere instead.
        if hardware.isRunningSomewhere(output) { return .unavailable(.outputBusy) }

        let savedVolume = hardware.outputVolume(output)
        guard hardware.setStereoHFP(true, on: output) == noErr else { return .unavailable(.formatChangeFailed) }
        engagement = Engagement(output: output, input: input, savedVolume: savedVolume)
        if let uid = hardware.uid(of: output) { defaults.set(uid, forKey: Self.engagedOutputDefaultsKey) }
        // Even if SCO never shows up, the request was accepted, so it counts as engaged and is restored.
        if waitUntil(timeout: timing.scoTimeout, { self.hardware.audioProfile(output) == .sco }) {
            sleep(timing.settle)
            if let savedVolume { hardware.setOutputVolume(savedVolume, on: output) }
        }
        return .engaged
    }

    private func release(_ engagement: Engagement, waitForA2DP: Bool) {
        keeper.stopHolding()
        self.engagement = nil
        defer { defaults.removeObject(forKey: Self.engagedOutputDefaultsKey) }
        guard hardware.isAlive(engagement.output) else { return }
        if waitForA2DP {
            // BTAudioHAL ignores btfo=0 while input IO is still running.
            _ = waitUntil(timeout: timing.inputIdleTimeout) { !self.hardware.isRunningSomewhere(engagement.input) }
            sleep(timing.settle)
        }
        hardware.setStereoHFP(false, on: engagement.output)
        guard waitForA2DP else { return }
        if waitUntil(timeout: timing.a2dpTimeout, { self.hardware.audioProfile(engagement.output) == .a2dp }),
           let savedVolume = engagement.savedVolume {
            hardware.setOutputVolume(savedVolume, on: engagement.output)
        }
    }

    /// The headset disappeared: drop bookkeeping without touching btfo.
    private func forget(input: AudioDeviceID) {
        guard let engagement, engagement.input == input || !hardware.isAlive(engagement.output) else { return }
        keeper.stopHolding()
        self.engagement = nil
        defaults.removeObject(forKey: Self.engagedOutputDefaultsKey)
    }

    private func performRecovery() {
        guard engagement == nil, let uid = defaults.string(forKey: Self.engagedOutputDefaultsKey) else { return }
        defaults.removeObject(forKey: Self.engagedOutputDefaultsKey)
        guard let output = hardware.device(forUID: uid), hardware.isAlive(output),
              hardware.audioProfile(output) == .sco else { return }
        hardware.setStereoHFP(false, on: output)
    }

    private func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            if condition() { return true }
            if Date() >= deadline { return false }
            sleep(timing.pollInterval)
        }
    }
}

/// Candidate inputs when the requested microphone can't start. A Bluetooth system default is never
/// used before the built-in microphone, so a failed start doesn't silently move to AirPods.
public enum MicrophoneFallbackCandidate<Device: Equatable>: Equatable {
    case device(Device)
    case systemDefault

    public static func order(requested: Device?, defaultInputIsBluetooth: Bool, builtIn: Device?) -> [MicrophoneFallbackCandidate] {
        var result: [MicrophoneFallbackCandidate] = requested.map { [.device($0)] } ?? []
        if defaultInputIsBluetooth, let builtIn, builtIn != requested { result.append(.device(builtIn)) }
        result.append(.systemDefault)
        return result
    }
}
#endif
