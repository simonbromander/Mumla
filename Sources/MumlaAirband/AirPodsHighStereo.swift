import Combine
import Foundation

/// What the AirPods audio link is doing right now, for Mumla's own labels.
public enum AirPodsAudioStatus: Equatable, Sendable {
    case off
    case noSupportedHeadset
    case switching
    case turningOff
    case highStereo
    case lowerQualityStereo(kilohertz: Int)
    case mono
    case waitingForOtherMicApp
    case waitingForAudioPause
    case paused
    case blockedByAccessory(names: [String])
}

/// Airband presets: how long High Stereo is held when the mic is not in use.
public enum AirPodsAudioMode: String, CaseIterable, Identifiable, Sendable {
    case balanced
    case alwaysReady
    case batterySaver

    public var id: String { rawValue }
}

/// Mumla's public entry point to the vendored Airband engine.
/// It keeps AirPods in 48 kHz High Stereo while a microphone is open, and keeps the mic warm.
@MainActor
public final class AirPodsHighStereo: ObservableObject {
    @Published public private(set) var status: AirPodsAudioStatus = .noSupportedHeadset
    @Published public private(set) var headsetName: String?
    @Published public private(set) var isEnabled = false
    @Published public private(set) var mode: AirPodsAudioMode?
    /// True while the silent input hold keeps the AirPods mic ready (Airband's "Instant Mic").
    @Published public private(set) var isMicReady = false

    private let controller: AirbandController
    private var observerID: UUID?

    public init() {
        controller = AirbandController()
        observerID = controller.addStateObserver { [weak self] in self?.sync() }
        sync()
    }

    /// A static instance for design snapshots. It never touches CoreAudio or Bluetooth.
    public init(previewHeadsetName: String?, status: AirPodsAudioStatus, isEnabled: Bool,
                mode: AirPodsAudioMode? = .balanced, isMicReady: Bool = false) {
        controller = AirbandController(previewHeadset: nil, previewState: .off, previewEnabled: isEnabled, previewKeeperHolding: isMicReady)
        self.status = status
        self.headsetName = previewHeadsetName
        self.isEnabled = isEnabled
        self.mode = mode
        self.isMicReady = isMicReady
    }

    init(controller: AirbandController) {
        self.controller = controller
        observerID = controller.addStateObserver { [weak self] in self?.sync() }
        sync()
    }

    public func setEnabled(_ enabled: Bool) {
        controller.isEnabled = enabled
        sync()
    }

    public func setMode(_ mode: AirPodsAudioMode) {
        controller.applyPreset(Self.preset(for: mode))
        sync()
    }

    /// Returns the AirPods to normal audio before the app quits. Blocks until the release is sent.
    public func shutdown() {
        controller.shutdownForTermination()
    }

    private func sync() {
        let newStatus = Self.status(for: controller.state)
        if status != newStatus { status = newStatus }
        let name = controller.selectedHeadset?.name
        if headsetName != name { headsetName = name }
        if isEnabled != controller.isEnabled { isEnabled = controller.isEnabled }
        let newMode = controller.activePreset.map(Self.mode(for:))
        if mode != newMode { mode = newMode }
        if isMicReady != controller.isKeeperHolding { isMicReady = controller.isKeeperHolding }
    }

    static func status(for state: AirbandModeState) -> AirPodsAudioStatus {
        switch state {
        case .off: return .off
        case .noSupportedDevice: return .noSupportedHeadset
        case .enabling: return .switching
        case .disabling: return .turningOff
        case .activeHighStereo: return .highStereo
        case .activeLowOrDegraded(let rate):
            if rate > 0 && rate <= 16_000 { return .mono }
            if rate > 0 { return .lowerQualityStereo(kilohertz: Int((rate / 1000).rounded())) }
            return .highStereo
        case .pendingMicReset: return .waitingForOtherMicApp
        case .pendingAudioPause: return .waitingForAudioPause
        case .pausedForIdleOrLock: return .paused
        case .blockedByBluetoothHID(let devices): return .blockedByAccessory(names: devices)
        }
    }

    private static func preset(for mode: AirPodsAudioMode) -> AirbandPreset {
        switch mode {
        case .balanced: return .balanced
        case .alwaysReady: return .alwaysReady
        case .batterySaver: return .batterySaver
        }
    }

    private static func mode(for preset: AirbandPreset) -> AirPodsAudioMode {
        switch preset {
        case .balanced: return .balanced
        case .alwaysReady: return .alwaysReady
        case .batterySaver: return .batterySaver
        }
    }
}
