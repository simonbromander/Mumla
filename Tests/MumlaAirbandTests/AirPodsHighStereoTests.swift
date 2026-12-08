import Foundation
import XCTest
@testable import MumlaAirband

@MainActor
final class AirPodsHighStereoTests: XCTestCase {
    private var hardware: ScriptedHeadsetHardware!
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        hardware = ScriptedHeadsetHardware()
        suiteName = "com.mumla.airpods.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeAirPods() -> AirPodsHighStereo {
        var timing = HighStereoTimingConfig.default
        timing.inputIdlePollInterval = 0.01
        timing.a2dpPollInterval = 0.01
        timing.scoPollInterval = 0.01
        timing.postSCOSettle = 0.01
        timing.postInputIdleSettle = 0.01
        timing.postEngageRefreshDelays = [0.05]
        var volume = StereoHFPTransitionConfig.default
        volume.fadeOutDuration = 0.01
        volume.fadeOutSteps = 2
        volume.fadeOutMaxDuration = 0.02
        volume.postFadeOutSettle = 0
        volume.entryFadeInDuration = 0.01
        volume.entryFadeInSteps = 2
        volume.entrySettleDelay = 0.05
        volume.volumeSyncInterval = 0.01
        volume.volumeSyncTimeout = 0.1
        volume.rebalanceCheckDelays = []
        let controller = AirbandController(
            hardware: hardware,
            inputKeeper: RecordingInputKeeper(hardware: hardware),
            defaults: defaults,
            timing: timing,
            volumeConfig: volume,
            micAuthorization: { .authorized },
            integratesWithSystem: false
        )
        return AirPodsHighStereo(controller: controller)
    }

    private func waitUntil(_ description: String, timeout: TimeInterval = 2, _ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertTrue(condition(), "Timed out waiting for: \(description)")
    }

    func testStartsOffAndDefaultsToBalanced() {
        let airPods = makeAirPods()
        waitUntil("headset discovered") { airPods.headsetName != nil }
        XCTAssertFalse(airPods.isEnabled)
        XCTAssertEqual(airPods.status, .off)
        XCTAssertEqual(airPods.mode, .balanced)
        XCTAssertTrue(hardware.btfoWrites.isEmpty, "Must not touch the AirPods while turned off")
    }

    func testEnablingReachesHighStereoAndDisablingReleases() {
        let airPods = makeAirPods()
        waitUntil("headset discovered") { airPods.headsetName != nil }
        airPods.setEnabled(true)
        waitUntil("48 kHz High Stereo") { airPods.status == .highStereo }
        XCTAssertTrue(airPods.isEnabled)
        XCTAssertEqual(hardware.btfoWrites.last, 1)

        airPods.setEnabled(false)
        waitUntil("back to normal audio") { airPods.status == .off }
        XCTAssertEqual(hardware.btfoWrites.last, 0)
    }

    func testModeSelectionPersists() {
        let airPods = makeAirPods()
        airPods.setMode(.batterySaver)
        XCTAssertEqual(airPods.mode, .batterySaver)
        airPods.setMode(.alwaysReady)
        XCTAssertEqual(airPods.mode, .alwaysReady)
    }

    func testStatusMapping() {
        XCTAssertEqual(AirPodsHighStereo.status(for: .activeLowOrDegraded(sampleRate: 16_000)), .mono)
        XCTAssertEqual(AirPodsHighStereo.status(for: .activeLowOrDegraded(sampleRate: 24_000)), .lowerQualityStereo(kilohertz: 24))
        XCTAssertEqual(AirPodsHighStereo.status(for: .blockedByBluetoothHID(devices: ["MX Keys"])), .blockedByAccessory(names: ["MX Keys"]))
        XCTAssertEqual(AirPodsHighStereo.status(for: .pausedForIdleOrLock(reason: "Sleep")), .paused)
    }
}
