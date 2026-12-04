import AppKit
import CoreAudio
import MumlaAudio
import MumlaCore
@testable import MumlaMac
import XCTest

@MainActor
final class InstantMicSettingTests: XCTestCase {
    func testSettingIsOffByDefaultAndDecodesFromOlderFiles() throws {
        XCTAssertFalse(AppSettings.default.instantMicEnabled)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertFalse(decoded.instantMicEnabled)
        var settings = AppSettings.default
        settings.instantMicEnabled = true
        let roundTrip = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertTrue(roundTrip.instantMicEnabled)
    }

    func testLegacyHiddenKeyMigratesOnceAndIsRemoved() {
        let suite = "InstantMicSettingTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = MicrophoneRouteCoordinator.legacyInstantMicDefaultsKey

        var settings = AppSettings.default
        XCTAssertFalse(AppCoordinator.migrateLegacyInstantMic(&settings, defaults: defaults))

        defaults.set(true, forKey: key)
        XCTAssertTrue(AppCoordinator.migrateLegacyInstantMic(&settings, defaults: defaults))
        XCTAssertTrue(settings.instantMicEnabled)
        XCTAssertNil(defaults.object(forKey: key))

        var off = AppSettings.default
        defaults.set(false, forKey: key)
        XCTAssertFalse(AppCoordinator.migrateLegacyInstantMic(&off, defaults: defaults))
        XCTAssertFalse(off.instantMicEnabled)
        XCTAssertNil(defaults.object(forKey: key))
    }

    func testToggleSavesSettingAndReachesRouter() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let router = MicrophoneRouteCoordinator(hardware: NoBluetoothHardware(), keeper: InputKeeper(),
                                                environment: StereoHFPEnvironment(isSupported: true),
                                                timing: .immediate, sleep: { _ in })
        let store = AppSettingsStore(directory: directory)
        let coordinator = AppCoordinator(recorder: MicrophoneRecorder(), transcriber: nil,
            historyStore: DictationHistoryStore(directory: directory), dictionaryStore: DictionaryStore(directory: directory),
            settingsStore: store, modelDirectory: nil, pasteboard: NSPasteboard(name: .init(UUID().uuidString)),
            inputDeviceProvider: { [] }, microphoneRoute: router)
        XCTAssertTrue(coordinator.isInstantMicSupported)
        XCTAssertFalse(router.instantMicEnabled)

        coordinator.setInstantMicEnabled(true)
        XCTAssertTrue(coordinator.settings.instantMicEnabled)
        XCTAssertTrue(router.instantMicEnabled)
        XCTAssertTrue(try store.load().instantMicEnabled)

        coordinator.setInstantMicEnabled(false)
        XCTAssertFalse(router.instantMicEnabled)
        XCTAssertFalse(try store.load().instantMicEnabled)
    }

    func testUnsupportedPlatformReportsInstantMicUnavailable() {
        let router = MicrophoneRouteCoordinator(hardware: NoBluetoothHardware(), keeper: InputKeeper(),
                                                environment: StereoHFPEnvironment(isSupported: false))
        XCTAssertFalse(router.isPlatformSupported)
    }
}

/// A Mac with only a built-in microphone; nothing here can touch real Bluetooth hardware.
private final class NoBluetoothHardware: BluetoothAudioHardware {
    func defaultInputDevice() -> AudioDeviceID? { 1 }
    func device(forUID uid: String) -> AudioDeviceID? { uid == "builtin" ? 1 : nil }
    func uid(of device: AudioDeviceID) -> String? { device == 1 ? "builtin" : nil }
    func isBluetooth(_ device: AudioDeviceID) -> Bool { false }
    func isAlive(_ device: AudioDeviceID) -> Bool { device == 1 }
    func isRunningSomewhere(_ device: AudioDeviceID) -> Bool { false }
    func builtInInputDevice() -> AudioDeviceID? { 1 }
    func pairedOutput(forInput input: AudioDeviceID) -> AudioDeviceID? { nil }
    func supportsStereoHFP(_ output: AudioDeviceID) -> Bool { false }
    func audioProfile(_ output: AudioDeviceID) -> BluetoothAudioProfile? { nil }
    func setStereoHFP(_ enabled: Bool, on output: AudioDeviceID) -> OSStatus { XCTFail("No Bluetooth writes"); return -1 }
    func outputVolume(_ output: AudioDeviceID) -> Float? { nil }
    func setOutputVolume(_ volume: Float, on output: AudioDeviceID) {}
}
