import CoreAudio
import Foundation
import MumlaAudio
import XCTest

final class MicrophoneRouteTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName = ""

    override func setUp() {
        super.setUp()
        suiteName = "MicrophoneRouteTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeRouter(_ hardware: FakeBluetoothHardware, keeper: FakeKeeper = FakeKeeper(),
                            supported: Bool = true, enabled: Bool = true) -> MicrophoneRouteCoordinator {
        let router = MicrophoneRouteCoordinator(hardware: hardware, keeper: keeper,
                                                environment: StereoHFPEnvironment(isSupported: supported),
                                                timing: .immediate, defaults: defaults, sleep: { _ in })
        router.setInstantMicEnabled(enabled)
        return router
    }

    func testSettingOffMakesNoRouteChangesAndFollowsEarlierBehaviour() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper, enabled: false)

        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil), MicrophoneRoute(inputUID: nil, kind: .systemDefault),
                       "The default input is followed as before, with no built-in fallback")
        router.endSynchronously()
        XCTAssertEqual(router.beginSynchronously(pinnedUID: "usb"), MicrophoneRoute(inputUID: "usb", kind: .pinned))
        router.endSynchronously()
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        router.recoverAfterUnexpectedExitSynchronously()
        router.releaseSynchronously()

        XCTAssertEqual(hardware.formatWrites, [], "No btfo writes while the setting is off")
        XCTAssertEqual(hardware.profile, .a2dp)
        XCTAssertEqual(hardware.volumeWrites, 0)
        XCTAssertEqual(keeper.starts, 0)
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testTurningTheSettingOffDuringRecordingRestoresWhenItEnds() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil).kind, .stereoHFP)
        router.setInstantMicEnabled(false)
        router.refreshInstantMicSynchronously(pinnedUID: nil) // ignored while recording
        XCTAssertEqual(hardware.profile, .sco)
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
        XCTAssertEqual(hardware.profile, .a2dp)
        XCTAssertFalse(keeper.isHolding)
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testDefaultAirPodsSwitchToStereoHFPAndRestoreA2DPWithVolume() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.volume = 0.42
        let router = makeRouter(hardware)

        let route = router.beginSynchronously(pinnedUID: nil)
        XCTAssertEqual(route, MicrophoneRoute(inputUID: "airpods:input", kind: .stereoHFP))
        XCTAssertEqual(hardware.formatWrites, [true])
        XCTAssertEqual(hardware.profile, .sco)
        XCTAssertEqual(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey), "airpods:output")

        hardware.volume = 1 // Stereo HFP comes up loud; restoring puts it back.
        router.setInstantMicEnabled(false) // With the setting on, Instant Mic keeps Stereo HFP after recording; off restores.
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
        XCTAssertEqual(hardware.profile, .a2dp)
        XCTAssertEqual(hardware.volume, 0.42)
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testAlreadyHFPIsLeftAloneAndNotRestored() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.profile = .sco
        let router = makeRouter(hardware)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil).kind, .alreadyHFP)
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [])
        XCTAssertEqual(hardware.profile, .sco)
    }

    func testBusyOutputKeepsA2DPAndUsesBuiltInMicrophone() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.running.insert(FakeBluetoothHardware.output)
        let router = makeRouter(hardware)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil),
                       MicrophoneRoute(inputUID: "builtin", kind: .builtInFallback, unavailableReason: .outputBusy))
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [])
    }

    func testUnsupportedPlatformOrDeviceOrFailedCallFallsBackToBuiltIn() {
        let old = FakeBluetoothHardware.airPodsDefault()
        XCTAssertEqual(makeRouter(old, supported: false).beginSynchronously(pinnedUID: nil),
                       MicrophoneRoute(inputUID: "builtin", kind: .builtInFallback, unavailableReason: .unsupportedPlatform))

        let unsupported = FakeBluetoothHardware.airPodsDefault()
        unsupported.stereoHFPSupported = false
        XCTAssertEqual(makeRouter(unsupported).beginSynchronously(pinnedUID: nil).unavailableReason, .unsupportedDevice)

        let failing = FakeBluetoothHardware.airPodsDefault()
        failing.formatStatus = kAudioHardwareUnspecifiedError
        let router = makeRouter(failing)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil),
                       MicrophoneRoute(inputUID: "builtin", kind: .builtInFallback, unavailableReason: .formatChangeFailed))
        router.endSynchronously()
        XCTAssertEqual(failing.formatWrites, [true], "A rejected request is not followed by a restore")
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testNonBluetoothDefaultUsesSystemDefault() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.defaultInput = FakeBluetoothHardware.builtIn
        XCTAssertEqual(makeRouter(hardware).beginSynchronously(pinnedUID: nil),
                       MicrophoneRoute(inputUID: nil, kind: .systemDefault, unavailableReason: .notBluetooth))
    }

    func testPinnedDeviceAlwaysWins() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.devices["usb"] = FakeBluetoothHardware.usb
        let router = makeRouter(hardware)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: "usb"),
                       MicrophoneRoute(inputUID: "usb", kind: .pinned, unavailableReason: .notBluetooth))
        XCTAssertEqual(hardware.formatWrites, [])
        router.endSynchronously()

        hardware.running.insert(FakeBluetoothHardware.output)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: "airpods:input"),
                       MicrophoneRoute(inputUID: "airpods:input", kind: .pinned, unavailableReason: .outputBusy),
                       "A pinned AirPods stays pinned even when Stereo HFP can't engage")
        router.endSynchronously()

        XCTAssertEqual(router.beginSynchronously(pinnedUID: "gone"), MicrophoneRoute(inputUID: "gone", kind: .pinned))
    }

    func testPinnedAirPodsStillGetStereoHFP() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.defaultInput = FakeBluetoothHardware.builtIn
        let router = makeRouter(hardware)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: "airpods:input"),
                       MicrophoneRoute(inputUID: "airpods:input", kind: .stereoHFP))
        router.setInstantMicEnabled(false) // With the setting on, Instant Mic keeps Stereo HFP after recording; off restores.
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
    }

    func testOverlappingRecordingsRestoreOnlyAfterTheLastEnds() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let router = makeRouter(hardware)
        _ = router.beginSynchronously(pinnedUID: nil)
        _ = router.beginSynchronously(pinnedUID: nil)
        XCTAssertEqual(hardware.formatWrites, [true], "The second start reuses the engagement")
        router.endSynchronously()
        XCTAssertEqual(hardware.profile, .sco)
        router.setInstantMicEnabled(false) // With the setting on, Instant Mic keeps Stereo HFP after recording; off restores.
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
    }

    func testRequestThatNeverReachesSCOIsStillRestored() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.formatChangesProfile = false
        let router = makeRouter(hardware)
        XCTAssertEqual(router.beginSynchronously(pinnedUID: nil).kind, .stereoHFP)
        router.setInstantMicEnabled(false) // With the setting on, Instant Mic keeps Stereo HFP after recording; off restores.
        router.endSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
    }

    func testTerminationReleasesSynchronously() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper)
        router.setInstantMicEnabled(true)
        _ = router.beginSynchronously(pinnedUID: nil)
        router.releaseSynchronously()
        XCTAssertEqual(hardware.formatWrites, [true, false])
        XCTAssertFalse(keeper.isHolding)
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testCrashRecoveryRestoresA2DPFromMarker() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.profile = .sco
        defaults.set("airpods:output", forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey)
        makeRouter(hardware).recoverAfterUnexpectedExitSynchronously()
        XCTAssertEqual(hardware.formatWrites, [false])
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))

        let clean = FakeBluetoothHardware.airPodsDefault()
        clean.profile = .sco
        makeRouter(clean).recoverAfterUnexpectedExitSynchronously()
        XCTAssertEqual(clean.formatWrites, [], "Without a marker, someone else's HFP is untouched")
    }

    func testInstantMicIsOffByDefault() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper, enabled: false)
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        XCTAssertEqual(hardware.formatWrites, [])
        _ = router.beginSynchronously(pinnedUID: nil)
        XCTAssertFalse(keeper.isHolding)
        router.endSynchronously()
        XCTAssertEqual(keeper.starts, 0)
    }

    func testInstantMicHoldsWarmAndReleasesWhenDisabledOrDisconnected() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper)
        router.setInstantMicEnabled(true)

        router.refreshInstantMicSynchronously(pinnedUID: nil)
        XCTAssertTrue(keeper.isHolding)
        XCTAssertEqual(keeper.heldDevice, FakeBluetoothHardware.input)
        XCTAssertEqual(hardware.formatWrites, [true])

        _ = router.beginSynchronously(pinnedUID: nil)
        router.endSynchronously()
        XCTAssertTrue(keeper.isHolding, "Instant Mic keeps Stereo HFP after recording")
        XCTAssertEqual(hardware.formatWrites, [true])

        router.setInstantMicEnabled(false)
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        XCTAssertFalse(keeper.isHolding)
        XCTAssertEqual(hardware.formatWrites, [true, false])

        router.setInstantMicEnabled(true)
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        XCTAssertTrue(keeper.isHolding)
        hardware.alive.remove(FakeBluetoothHardware.output)
        hardware.alive.remove(FakeBluetoothHardware.input)
        keeper.simulateDeviceDied()
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        XCTAssertFalse(keeper.isHolding)
        XCTAssertEqual(hardware.formatWrites, [true, false, true], "A vanished device gets no btfo write")
        XCTAssertNil(defaults.string(forKey: MicrophoneRouteCoordinator.engagedOutputDefaultsKey))
    }

    func testInstantMicReleasesWhenAnotherMicrophoneIsPinned() {
        let hardware = FakeBluetoothHardware.airPodsDefault()
        hardware.devices["usb"] = FakeBluetoothHardware.usb
        let keeper = FakeKeeper()
        let router = makeRouter(hardware, keeper: keeper)
        router.setInstantMicEnabled(true)
        router.refreshInstantMicSynchronously(pinnedUID: nil)
        router.refreshInstantMicSynchronously(pinnedUID: "usb")
        XCTAssertFalse(keeper.isHolding)
        XCTAssertEqual(hardware.formatWrites, [true, false])
    }

    func testFallbackOrderNeverPrefersBluetoothDefault() {
        typealias Candidate = MicrophoneFallbackCandidate<Int>
        XCTAssertEqual(Candidate.order(requested: 7, defaultInputIsBluetooth: true, builtIn: 1),
                       [.device(7), .device(1), .systemDefault])
        XCTAssertEqual(Candidate.order(requested: nil, defaultInputIsBluetooth: true, builtIn: 1),
                       [.device(1), .systemDefault])
        XCTAssertEqual(Candidate.order(requested: 7, defaultInputIsBluetooth: false, builtIn: 1),
                       [.device(7), .systemDefault])
        XCTAssertEqual(Candidate.order(requested: 1, defaultInputIsBluetooth: true, builtIn: 1),
                       [.device(1), .systemDefault])
        XCTAssertEqual(Candidate.order(requested: nil, defaultInputIsBluetooth: false, builtIn: nil), [.systemDefault])
    }
}

// MARK: - Fakes

private final class FakeBluetoothHardware: BluetoothAudioHardware {
    static let input: AudioDeviceID = 10
    static let output: AudioDeviceID = 11
    static let builtIn: AudioDeviceID = 20
    static let usb: AudioDeviceID = 30

    var devices: [String: AudioDeviceID] = [:]
    var defaultInput: AudioDeviceID?
    var bluetooth: Set<AudioDeviceID> = []
    var alive: Set<AudioDeviceID> = []
    var running: Set<AudioDeviceID> = []
    var stereoHFPSupported = true
    var profile: BluetoothAudioProfile = .a2dp
    var formatStatus: OSStatus = noErr
    var formatChangesProfile = true
    var formatWrites: [Bool] = []
    var volume: Float? = 0.5
    var volumeWrites = 0

    static func airPodsDefault() -> FakeBluetoothHardware {
        let hardware = FakeBluetoothHardware()
        hardware.devices = ["airpods:input": input, "airpods:output": output, "builtin": builtIn]
        hardware.defaultInput = input
        hardware.bluetooth = [input, output]
        hardware.alive = [input, output, builtIn, usb]
        return hardware
    }

    func defaultInputDevice() -> AudioDeviceID? { defaultInput }
    func device(forUID uid: String) -> AudioDeviceID? { devices[uid].flatMap { alive.contains($0) ? $0 : nil } }
    func uid(of device: AudioDeviceID) -> String? { devices.first { $0.value == device }?.key }
    func isBluetooth(_ device: AudioDeviceID) -> Bool { bluetooth.contains(device) }
    func isAlive(_ device: AudioDeviceID) -> Bool { alive.contains(device) }
    func isRunningSomewhere(_ device: AudioDeviceID) -> Bool { running.contains(device) }
    func builtInInputDevice() -> AudioDeviceID? { Self.builtIn }
    func pairedOutput(forInput input: AudioDeviceID) -> AudioDeviceID? { input == Self.input ? Self.output : nil }
    func supportsStereoHFP(_ output: AudioDeviceID) -> Bool { output == Self.output && stereoHFPSupported }
    func audioProfile(_ output: AudioDeviceID) -> BluetoothAudioProfile? { profile }
    func setStereoHFP(_ enabled: Bool, on output: AudioDeviceID) -> OSStatus {
        formatWrites.append(enabled)
        guard formatStatus == noErr else { return formatStatus }
        if formatChangesProfile { profile = enabled ? .sco : .a2dp }
        if enabled { volume = 1 }
        return noErr
    }
    func outputVolume(_ output: AudioDeviceID) -> Float? { volume }
    func setOutputVolume(_ volume: Float, on output: AudioDeviceID) { volumeWrites += 1; self.volume = volume }
}

private final class FakeKeeper: InputKeeping {
    var onDeviceDied: (@Sendable (AudioDeviceID) -> Void)?
    private(set) var heldDevice: AudioDeviceID?
    private(set) var starts = 0
    var isHolding: Bool { heldDevice != nil }

    func startHolding(inputDevice: AudioDeviceID) -> Bool { starts += 1; heldDevice = inputDevice; return true }
    func stopHolding() { heldDevice = nil }
    func simulateDeviceDied() {
        guard let device = heldDevice else { return }
        heldDevice = nil
        onDeviceDied?(device)
    }
}
