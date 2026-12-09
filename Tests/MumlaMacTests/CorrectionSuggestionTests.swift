import AppKit
import MumlaAudio
import MumlaCore
import MumlaUI
import XCTest
@testable import MumlaMac

@MainActor
final class CorrectionSuggestionTests: XCTestCase {
    private var directory: URL!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSuggestionWaitsForAcceptBeforeSavingToTheDictionary() throws {
        let coordinator = makeCoordinator()
        var presentations = 0
        coordinator.showPill = { presentations += 1 }
        let entry = DictionaryEntry(original: "Kubernetis", replacement: "Kubernetes")

        coordinator.suggestCorrection(entry)

        XCTAssertEqual(coordinator.pillState, .suggestion(entry))
        XCTAssertEqual(presentations, 1)
        XCTAssertTrue(coordinator.dictionaryEntries.isEmpty)
        XCTAssertTrue(try DictionaryStore(directory: directory).load().isEmpty)

        coordinator.acceptCorrectionSuggestion()

        XCTAssertEqual(coordinator.dictionaryEntries.map(\.replacement), ["Kubernetes"])
        XCTAssertEqual(try DictionaryStore(directory: directory).load().map(\.original), ["Kubernetis"])
        XCTAssertEqual(coordinator.pillState, .message(mText("Lade till Kubernetes", "Added Kubernetes")))
    }

    func testNotNowHidesThePillAndSavesNothing() throws {
        let coordinator = makeCoordinator()
        var dismissals = 0
        coordinator.hidePill = { dismissals += 1 }
        coordinator.suggestCorrection(DictionaryEntry(original: "Kubernetis", replacement: "Kubernetes"))

        coordinator.declineCorrectionSuggestion()

        XCTAssertEqual(coordinator.pillState, .hidden)
        XCTAssertEqual(dismissals, 1)
        XCTAssertTrue(try DictionaryStore(directory: directory).load().isEmpty)
    }

    func testKnownWordIsNotSuggested() throws {
        let coordinator = makeCoordinator()
        coordinator.addDictionaryEntry(original: "Kubernetis", replacement: "Kubernetes")

        coordinator.suggestCorrection(DictionaryEntry(original: "kubernetis", replacement: "Kubernetes"))

        XCTAssertEqual(coordinator.pillState, .hidden)
    }

    func testSuggestionNeverReplacesABusyPill() {
        let coordinator = makeCoordinator()
        let record = DictationRecord(text: "Hej", language: .swedish)
        for state in [PillState.transcribing, .transcript(record, copied: false), .listening(elapsedSeconds: 2)] {
            coordinator.pillState = state
            coordinator.suggestCorrection(DictionaryEntry(original: "Kubernetis", replacement: "Kubernetes"))
            XCTAssertEqual(coordinator.pillState, state)
        }
    }

    func testAcceptAndDeclineDoNothingWithoutASuggestion() throws {
        let coordinator = makeCoordinator()
        coordinator.pillState = .message("Hello")
        coordinator.acceptCorrectionSuggestion()
        coordinator.declineCorrectionSuggestion()
        XCTAssertEqual(coordinator.pillState, .message("Hello"))
        XCTAssertTrue(try DictionaryStore(directory: directory).load().isEmpty)
    }

    func testSuggestionTakesClicksInTheMinimalOverlay() {
        let state = PillState.suggestion(DictionaryEntry(original: "Kubernetis", replacement: "Kubernetes"))
        XCTAssertFalse(PillView.usesMinimalLayout(for: state, style: .minimal))
        XCTAssertEqual(PillView.size(for: state, style: .minimal), NSSize(width: PillView.width, height: 92))
    }

    private func makeCoordinator() -> AppCoordinator {
        AppCoordinator(recorder: MicrophoneRecorder(), transcriber: nil,
                       historyStore: DictationHistoryStore(directory: directory),
                       dictionaryStore: DictionaryStore(directory: directory),
                       settingsStore: AppSettingsStore(directory: directory), modelDirectory: nil,
                       pasteboard: NSPasteboard(name: .init(UUID().uuidString)))
    }
}
