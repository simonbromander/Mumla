import XCTest
import UIKit

// Mirrors the extension's compilation condition from project.yml.
#if MUMLA_DICTATION_ONLY_KEYBOARD
private let dictationOnlyKeyboard = true
#else
private let dictationOnlyKeyboard = false
#endif
/// An element that only the Mumla keyboard extension shows, in either surface.
private let mumlaKeyboardMarker = dictationOnlyKeyboard ? "keyboard.return" : "keyboard.key.h"

@MainActor
final class MumlaUITests: XCTestCase {
    func testRetiredNativePreferenceKeepsClassicAppearanceAndHistory() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-mumla.interfaceStyle", "native", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["Settings"].tap()
        app.buttons["appearance.dark"].tap()
        let styles = app.segmentedControls["settings.interface-style"]
        XCTAssertFalse(styles.exists)
        XCTAssertTrue(app.buttons["appearance.dark"].isSelected)
        capture("80-classic-migration-settings-dark", app: app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["tab.history"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertFalse(app.scrollViews.firstMatch.exists)
        capture("81-classic-migration-recorder-dark", app: app)
        app.buttons["tab.history"].tap()
        XCTAssertTrue(app.buttons["history.transcript"].firstMatch.waitForExistence(timeout: 5))
        capture("82-classic-migration-history", app: app)
        app.terminate()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["tab.history"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        XCTAssertFalse(styles.exists)
        XCTAssertTrue(app.buttons["appearance.dark"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.dark"].isSelected)
        app.buttons["appearance.system"].tap()
    }

    func testRetiredNativeRecorderUsesStereoTabsAndFitsInLightMode() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-mumla.interfaceStyle", "native", "-mumla.appearance", "light", "-AppleLanguages", "(en)"]
        app.launch()
        let dictateTab = app.buttons["tab.dictate"]
        XCTAssertTrue(dictateTab.waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        let record = app.buttons["recorder.record"].firstMatch
        XCTAssertTrue(record.isHittable)
        XCTAssertLessThanOrEqual(record.frame.maxY, dictateTab.frame.minY)
        XCTAssertFalse(app.scrollViews.firstMatch.exists)
        capture("83-classic-migration-recorder-light", app: app)
        app.buttons["tab.dictionary"].tap()
        capture("84-classic-migration-dictionary-light", app: app)
    }

    func testRetiredNativeRecorderFitsAtAccessibilityTextSize() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "--model-ready-fixture", "-mumla.interfaceStyle", "native", "-mumla.appearance", "light", "-AppleLanguages", "(en)", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let record = app.buttons["recorder.record"].firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        XCTAssertTrue(record.isHittable)
        let preview = app.staticTexts["latestTranscript.preview"]
        XCTAssertTrue(preview.isHittable)
        XCTAssertLessThanOrEqual(record.frame.maxY, preview.frame.minY)
        XCTAssertLessThanOrEqual(preview.frame.maxY, app.buttons["tab.dictate"].frame.minY)
        let copy = app.buttons["latestTranscript.copy"]
        XCTAssertTrue(copy.isHittable)
        XCTAssertLessThanOrEqual(copy.frame.maxY, app.buttons["tab.dictate"].frame.minY)
        XCTAssertFalse(app.scrollViews.firstMatch.exists)
        capture("85-classic-migration-recorder-accessibility", app: app)
    }

    func testVoiceNotesEmptyState() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["tab.voiceNotes"].tap()
        XCTAssertTrue(app.staticTexts["voiceNotes.empty"].waitForExistence(timeout: 5))
        capture("70-voice-notes-empty", app: app)
    }

    func testVoiceNotePlaybackCopyAndDelete() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-voice-notes", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["tab.voiceNotes"].tap()
        let note = app.buttons["voiceNotes.note"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(app.buttons["tab.voiceNotes"].frame.width, 44)
        capture("71-voice-notes-inbox", app: app)
        note.tap()
        XCTAssertTrue(app.staticTexts["voiceNotes.transcript"].waitForExistence(timeout: 5))
        app.buttons["voiceNotes.play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 2))
        app.buttons["voiceNotes.play"].tap()
        XCTAssertTrue(app.buttons["voiceNotes.play"].label.contains("Play recording"))
        app.buttons["voiceNotes.copy"].tap()
        XCTAssertTrue(app.buttons["voiceNotes.copy"].label.contains("Copied"))
        capture("72-voice-note-detail", app: app)
        app.buttons["voiceNotes.delete"].tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["voiceNotes.empty"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["tab.voiceNotes"].tap()
        XCTAssertTrue(app.staticTexts["voiceNotes.empty"].waitForExistence(timeout: 5))
    }

    func testContextChangesRequireNewPreviewAndAreDiscardedOnClose() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-formatting", "--formatting-success-fixture", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        app.buttons["transcript.format"].tap()
        let apply = app.buttons["format.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        XCTAssertTrue(apply.isEnabled)
        app.buttons["format.context-section"].tap()
        let context = app.textViews["format.context"]
        XCTAssertTrue(context.waitForExistence(timeout: 5))
        context.tap()
        context.typeText("When is the meeting?")
        XCTAssertFalse(apply.isEnabled)
        let scroll = app.scrollViews.firstMatch
        let update = app.buttons["format.update-context"]
        // Scroll inside the visible area, not the content inset hidden by the keyboard/footer.
        let visibleBottom = apply.frame.minY - 24
        let visibleHeight = visibleBottom - scroll.frame.minY
        let origin = app.coordinate(withNormalizedOffset: .zero)
        for _ in 0..<3 where update.frame.maxY > visibleBottom {
            origin.withOffset(CGVector(dx: scroll.frame.maxX - 2, dy: scroll.frame.minY + visibleHeight * 0.85))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(
                    CGVector(dx: scroll.frame.maxX - 2, dy: scroll.frame.minY + visibleHeight * 0.15)))
        }
        XCTAssertLessThanOrEqual(update.frame.maxY, visibleBottom)
        update.tap()
        let refreshed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: apply)
        XCTAssertEqual(XCTWaiter.wait(for: [refreshed], timeout: 5), .completed)
        capture("66-context-refreshed-preview", app: app)
        app.buttons["format.close"].tap()
        app.buttons["transcript.format"].tap()
        XCTAssertTrue(app.buttons["format.context-section"].waitForExistence(timeout: 5))
        app.buttons["format.context-section"].tap()
        XCTAssertTrue(context.waitForExistence(timeout: 5))
        XCTAssertEqual(context.value as? String, "")
    }

    func testSummaryPreviewSavesSeparatelyWithoutReplacingTranscript() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-formatting", "--summary-success-fixture", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        app.buttons["transcript.summarize"].tap()
        XCTAssertTrue(app.staticTexts["format.preview"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["format.context-section"].exists)
        XCTAssertEqual(app.staticTexts["format.preview"].label, "Vi ses klockan 14:30.")
        app.buttons["format.original"].tap()
        XCTAssertEqual(app.staticTexts["format.preview"].label, "hej Simon vi ses klockan 14:30")
        app.buttons["format.formatted"].tap()
        capture("63-summary-preview", app: app)
        app.buttons["format.apply"].tap()
        XCTAssertTrue(app.staticTexts["transcript.saved-summary"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textViews["transcript.text"].value as? String, "hej Simon vi ses klockan 14:30")
        XCTAssertEqual(app.staticTexts["transcript.saved-summary"].label, "Vi ses klockan 14:30.")
        if app.frame.width <= 400 {
            XCTAssertGreaterThan(app.textViews["transcript.text"].frame.height, 50)
        } else {
            XCTAssertGreaterThan(app.textViews["transcript.text"].frame.height, 20)
        }
        capture("64-summary-saved", app: app)
    }

    func testTextPreferencesSaveCancelAndReset() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        let preferences = app.buttons["settings.text-preferences"]
        for _ in 0..<4 where !preferences.isHittable { app.scrollViews.firstMatch.swipeUp() }
        preferences.tap()
        let editor = app.textViews["text-preferences.formatting"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.buttons["text-preferences.reset"].tap()
        editor.tap()
        editor.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) {
            app.menuItems["Select All"].tap()
        } else {
            editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (editor.value as? String)?.count ?? 0))
        }
        editor.typeText("Short paragraphs")
        app.buttons["text-preferences.save"].tap()
        preferences.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Short paragraphs")
        capture("65-text-preferences", app: app)
        app.buttons["text-preferences.reset"].tap()
        app.buttons["text-preferences.cancel"].tap()
        preferences.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Short paragraphs")
        app.buttons["text-preferences.reset"].tap()
        app.buttons["text-preferences.save"].tap()
        preferences.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Use sentence punctuation and short paragraphs. Preserve every word and the original language.")
    }

    func testFormattingUnavailableKeepsTranscriptAndDoesNotOfferApply() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-formatting", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        app.buttons["transcript.format"].tap()
        XCTAssertTrue(app.staticTexts["format.status"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["format.status"].label, "Apple Intelligence är avstängt")
        XCTAssertEqual(app.staticTexts["format.preview"].label, "hej Simon vi ses klockan 14:30")
        XCTAssertFalse(app.buttons["format.apply"].isEnabled)
        capture("60-formatting-unavailable", app: app)
        app.buttons["format.close"].tap()
        XCTAssertEqual(app.textViews["transcript.text"].value as? String, "hej Simon vi ses klockan 14:30")
    }

    func testFormattingPreviewRequiresAcceptanceAndCanRestoreOriginal() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-formatting", "--formatting-success-fixture", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        app.buttons["transcript.format"].tap()
        XCTAssertTrue(app.staticTexts["format.preview"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["format.preview"].label, "Hej Simon. Vi ses klockan 14:30.")
        app.buttons["format.original"].tap()
        XCTAssertEqual(app.staticTexts["format.preview"].label, "hej Simon vi ses klockan 14:30")
        app.buttons["format.formatted"].tap()
        capture("61-formatting-preview-fixture", app: app)
        app.buttons["format.close"].tap()
        XCTAssertEqual(app.textViews["transcript.text"].value as? String, "hej Simon vi ses klockan 14:30")
        app.buttons["transcript.format"].tap()
        XCTAssertTrue(app.buttons["format.apply"].waitForExistence(timeout: 5))
        app.buttons["format.apply"].tap()
        XCTAssertTrue(app.buttons["transcript.restore"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textViews["transcript.text"].value as? String, "Hej Simon. Vi ses klockan 14:30.")
        app.buttons["transcript.restore"].tap()
        XCTAssertEqual(app.textViews["transcript.text"].value as? String, "hej Simon vi ses klockan 14:30")
        XCTAssertFalse(app.buttons["transcript.restore"].exists)
    }

    func testFormattingLargeTextControlsFitDarkMode() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-formatting", "--formatting-success-fixture", "-mumla.appearance", "dark", "-AppleLanguages", "(sv)", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        app.buttons["transcript.format"].tap()
        XCTAssertTrue(app.buttons["format.apply"].waitForExistence(timeout: 5))
        for identifier in ["format.close", "format.retry", "format.apply"] {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.isHittable, identifier)
            XCTAssertGreaterThanOrEqual(button.frame.minX, app.frame.minX)
            XCTAssertLessThanOrEqual(button.frame.maxX, app.frame.maxX)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
            XCTAssertLessThanOrEqual(button.frame.height, 60)
        }
        XCTAssertFalse(app.buttons["format.retry"].frame.intersects(app.buttons["format.apply"].frame))
        capture("62-formatting-large-text-dark", app: app)
    }

    func testKeyboardEverydayTypingInRealExtension() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: false)
        app.terminate(); app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        let field = app.textViews["keyboard.hostField"]
        let language = app.buttons["keyboard.language"]
        if language.value as? String != "English" { language.tap() }
        let correction = app.buttons["keyboard.autocorrect"]
        if correction.value as? String != "On" { correction.tap() }
        for key in ["h", "e", "l", "l", "o"] { app.buttons["keyboard.key.\(key)"].tap() }
        XCTAssertEqual(field.value as? String, "Hello")
        XCTAssertTrue(app.buttons["keyboard.suggestion.0"].exists)
        XCTAssertEqual(app.buttons["keyboard.suggestion.0"].label, "Keep Hello")
        app.buttons["keyboard.space"].doubleTap()
        XCTAssertEqual(field.value as? String, "Hello. ")
        app.buttons["keyboard.key.e"].press(forDuration: 0.5)
        let accent = app.buttons["keyboard.accent.é"]
        XCTAssertTrue(accent.waitForExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, "Hello. ")
        capture("46-keyboard-accent-strip", app: app)
        accent.tap()
        XCTAssertEqual(field.value as? String, "Hello. É")
        app.buttons["keyboard.delete"].tap()
        app.buttons["keyboard.key.a"].press(forDuration: 0.5)
        XCTAssertTrue(app.buttons["keyboard.accent.å"].waitForExistence(timeout: 3))
        app.buttons["keyboard.key.h"].tap()
        XCTAssertEqual(field.value as? String, "Hello. H")
        XCTAssertFalse(app.buttons["keyboard.accent.å"].exists)
        app.buttons["keyboard.delete"].tap()
        for key in ["h", "e", "l", "l", "l", "o"] { app.buttons["keyboard.key.\(key)"].tap() }
        app.buttons["keyboard.space"].tap()
        XCTAssertEqual(field.value as? String, "Hello. Hello ")
        app.buttons["keyboard.delete"].tap()
        XCTAssertEqual(field.value as? String, "Hello. Helllo")
        let suggestion = app.buttons["keyboard.suggestion.1"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        XCTAssertEqual(suggestion.label, "Hello")
        capture("47-keyboard-local-suggestions", app: app)
        suggestion.tap()
        XCTAssertEqual(field.value as? String, "Hello. Hello ")
        let space = app.buttons["keyboard.space"]
        let start = space.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.4, thenDragTo: start.withOffset(CGVector(dx: -27, dy: 0)))
        app.buttons["keyboard.key.x"].tap()
        let moved = field.value as? String ?? ""
        XCTAssertEqual(moved.replacingOccurrences(of: "x", with: ""), "Hello. Hello ")
        XCTAssertNotEqual(moved, "Hello. Hello x")
        XCTAssertTrue(moved.hasPrefix("Hello. H"))
        language.tap()
        XCTAssertEqual(language.value as? String, "Svenska")
        assertKeyboardControlsFit(app)
        capture("48-keyboard-everyday-typing", app: app)
    }

    func testKeyboardLiteralFieldDisablesCorrectionsAndCapitalization() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "--keyboard-literal-field", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: false)
        app.terminate(); app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        for key in ["h", "e", "l", "l", "l", "o"] { app.buttons["keyboard.key.\(key)"].tap() }
        app.buttons["keyboard.space"].doubleTap()
        XCTAssertEqual(app.textViews["keyboard.hostField"].value as? String, "helllo  ")
        XCTAssertFalse(app.buttons["keyboard.suggestion.0"].exists)
        XCTAssertEqual(app.buttons["keyboard.autocorrect"].value as? String, "Off")
        XCTAssertFalse(app.buttons["keyboard.autocorrect"].isEnabled)
        capture("49-keyboard-literal-field", app: app)
    }

    func testKeyboardMicShowsAcknowledgementWithoutPretendingToRecord() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "--keyboard-session-fixture",
                               "--keyboard-delayed-command-fixture", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: true)
        app.terminate(); app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        let record = app.buttons["keyboard.record"]
        record.tap()
        let status = app.descendants(matching: .any).matching(identifier: "keyboard.status").firstMatch
        expectation(for: NSPredicate(format: "label CONTAINS %@", "ARMING MICROPHONE"), evaluatedWith: status)
        waitForExpectations(timeout: 2)
        XCTAssertFalse(record.isEnabled)
        XCTAssertFalse(app.buttons["keyboard.cancel"].exists)
        capture("50-keyboard-arming-acknowledgement", app: app)
        let stop = app.buttons["Stop dictation"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: stop)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["keyboard.cancel"].exists)
        stop.tap()
        expectation(for: NSPredicate(format: "value == %@", "Hej från Mumla."), evaluatedWith: app.textViews["keyboard.hostField"])
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons["keyboard.insert"].exists)
    }

    func testKeyboardExtensionInsertsSharedResultOnce() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "--keyboard-session-fixture", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: true)
        // A permissions change can relaunch the host without its fixture arguments.
        app.terminate()
        app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        let record = app.buttons["keyboard.record"]
        let ready = NSPredicate(format: "enabled == true")
        expectation(for: ready, evaluatedWith: record)
        waitForExpectations(timeout: 5)
        record.tap()
        let stop = app.buttons["Stop dictation"]
        XCTAssertTrue(stop.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["keyboard.cancel"].exists)
        capture("38-keyboard-real-recording-command", app: app)
        stop.tap()
        let field = app.textViews["keyboard.hostField"]
        expectation(for: NSPredicate(format: "value == %@", "Hej från Mumla."), evaluatedWith: field)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons["keyboard.insert"].exists)
        let typed: String
        if dictationOnlyKeyboard {
            // A second dictation is separated from the first by an automatic space.
            expectation(for: ready, evaluatedWith: record)
            waitForExpectations(timeout: 5)
            record.tap()
            XCTAssertTrue(stop.waitForExistence(timeout: 3))
            stop.tap()
            typed = "Hej från Mumla. Hej från Mumla."
            expectation(for: NSPredicate(format: "value == %@", typed), evaluatedWith: field)
            waitForExpectations(timeout: 5)
        } else {
            typed = "Hej från Mumla.å"
            app.buttons["keyboard.key.å"].tap()
            XCTAssertEqual(field.value as? String, typed)
        }
        capture("39-keyboard-real-insertion", app: app)
        if dictationOnlyKeyboard {
            app.buttons["keyboard.typingMode"].tap()
            XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
            assertKeyboardControlsFit(app)
            app.buttons["keyboard.dictationMode"].tap()
            XCTAssertTrue(app.buttons["keyboard.typingMode"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.buttons["keyboard.key.h"].exists)
            XCTAssertEqual(field.value as? String, typed)
        }
        app.buttons["keyboard.end"].tap()
        expectation(for: NSPredicate(format: "label == %@", "Enable dictation"), evaluatedWith: record)
        waitForExpectations(timeout: 5)
        record.tap()
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].label.contains("Start session"))
        XCTAssertEqual(app.staticTexts["keyboard.openedURL"].label, "none")
        XCTAssertEqual(field.value as? String, typed)
        app.buttons["keyboard.activationClose"].tap()
    }

    func testKeyboardExtensionTypesWithoutFullAccess() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: false)
        app.terminate()
        app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 5))
        if app.buttons["keyboard.language"].value as? String != "Svenska" { app.buttons["keyboard.language"].tap() }
        for key in ["h", "e", "j"] { app.buttons["keyboard.key.\(key)"].tap() }
        app.buttons["keyboard.space"].tap()
        for key in ["å", "ä", "ö"] { app.buttons["keyboard.key.\(key)"].tap() }
        XCTAssertEqual(app.textViews["keyboard.hostField"].value as? String, "Hej åäö")
        app.buttons["keyboard.delete"].tap()
        app.buttons["keyboard.return"].tap()
        XCTAssertEqual(app.textViews["keyboard.hostField"].value as? String, "Hej åä\n")
        app.buttons["keyboard.record"].tap()
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].label.contains("Full Access"))
        app.buttons["keyboard.activationClose"].tap()
        XCTAssertTrue(app.buttons["keyboard.key.h"].isHittable)
        XCTAssertEqual(app.staticTexts["keyboard.openedURL"].label, "none")
        capture("37-keyboard-real-extension", app: app)
    }

    func testKeyboardExtensionIdentifiesUnresponsiveSession() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-host", "--keyboard-stale-session-fixture", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 10))
        configureMumlaKeyboard(fullAccess: true)
        app.terminate(); app.launch()
        defer { restoreSystemKeyboard(app) }
        selectMumlaKeyboard(app)
        let status = app.descendants(matching: .any).matching(identifier: "keyboard.status").firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 3))
        expectation(for: NSPredicate(format: "label CONTAINS %@", "CONNECTION LOST"), evaluatedWith: status)
        waitForExpectations(timeout: 5)
        capture("44-keyboard-connection-lost", app: app)
        app.buttons["keyboard.record"].tap()
        let message = app.staticTexts["keyboard.activationMessage"]
        XCTAssertTrue(message.waitForExistence(timeout: 3))
        XCTAssertTrue(message.label.contains("not responding"))
        XCTAssertEqual(app.staticTexts["keyboard.openedURL"].label, "none")
        app.buttons["keyboard.activationClose"].tap()
        app.buttons[dictationOnlyKeyboard ? "keyboard.return" : "keyboard.key.h"].tap()
        XCTAssertEqual(app.textViews["keyboard.hostField"].value as? String, dictationOnlyKeyboard ? "\n" : "H")
        XCTAssertFalse(app.buttons["keyboard.cancel"].exists)
    }

    private func configureMumlaKeyboard(fullAccess: Bool) {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launchArguments = ["-AppleLanguages", "(en)"]
        settings.launch()
        for _ in 0..<5 where settings.buttons["BackButton"].exists { settings.buttons["BackButton"].tap() }
        let generalButton = settings.buttons["com.apple.settings.general"]
        let general = generalButton.exists ? generalButton : settings.staticTexts["General"].firstMatch
        for _ in 0..<4 where !general.isHittable { settings.swipeUp() }
        XCTAssertTrue(general.waitForExistence(timeout: 3)); general.tap()
        let keyboard = settings.staticTexts["Keyboard"].firstMatch
        for _ in 0..<4 where !keyboard.isHittable { settings.swipeUp() }
        keyboard.tap()
        settings.cells["KEYBOARDS"].tap()
        let installed = settings.cells.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Mumla")).firstMatch
        if !installed.exists {
            settings.buttons["AddNewKeyboard"].tap()
            let mumla = settings.cells.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Mumla")).firstMatch
            XCTAssertTrue(mumla.waitForExistence(timeout: 5)); mumla.tap()
        }
        let mumla = settings.cells.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Mumla")).firstMatch
        XCTAssertTrue(mumla.waitForExistence(timeout: 3)); mumla.tap()
        let access = settings.switches["Allow Full Access"]
        XCTAssertTrue(access.waitForExistence(timeout: 3))
        if (access.value as? String == "1") != fullAccess {
            access.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
                .withOffset(CGVector(dx: -25, dy: 0)).tap()
            if fullAccess {
                let allow = settings.buttons["Allow"].firstMatch
                if allow.waitForExistence(timeout: 2) { allow.tap() }
            }
        }
        if access.value as? String != (fullAccess ? "1" : "0") {
            let hierarchy = XCTAttachment(string: settings.debugDescription)
            hierarchy.lifetime = .keepAlways; add(hierarchy)
            capture("40-keyboard-access-settings", app: settings)
        }
        XCTAssertEqual(access.value as? String, fullAccess ? "1" : "0")
    }

    private func selectMumlaKeyboard(_ app: XCUIApplication) {
        XCTAssertTrue(app.textViews["keyboard.hostField"].waitForExistence(timeout: 5))
        app.textViews["keyboard.hostField"].tap()
        if !app.buttons[mumlaKeyboardMarker].exists {
            let globe = app.buttons["Next keyboard"].firstMatch
            XCTAssertTrue(globe.waitForExistence(timeout: 3)); globe.press(forDuration: 1)
            app.staticTexts["Mumla"].firstMatch.tap()
        }
        XCTAssertTrue(app.buttons[mumlaKeyboardMarker].waitForExistence(timeout: 5))
    }

    private func restoreSystemKeyboard(_ app: XCUIApplication) {
        // The dictation-only keyboard hides its own globe where iOS shows one; use the system globe then.
        let own = app.buttons["keyboard.globe"]
        let globe = own.exists ? own : app.buttons["Next keyboard"].firstMatch
        guard globe.exists && globe.isHittable else { return }
        globe.tap()
        let switched = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"), object: app.buttons[mumlaKeyboardMarker]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [switched], timeout: 5), .completed)
    }

    func testKeyboardTypingShiftSwedishLettersSymbolsAndDelete() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "-AppleLanguages", "(sv)"]
        app.launch()
        let shift = app.buttons["keyboard.shift"]
        XCTAssertTrue(shift.waitForExistence(timeout: 10))
        shift.tap()
        app.buttons["keyboard.key.h"].tap()
        app.buttons["keyboard.key.e"].tap()
        app.buttons["keyboard.key.j"].tap()
        app.buttons["keyboard.space"].tap()
        for key in ["å", "ä", "ö"] { app.buttons["keyboard.key.\(key)"].tap() }
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Hej åäö")
        app.buttons["keyboard.layout"].tap()
        for key in ["1", "2", "3"] { app.buttons["keyboard.key.\(key)"].tap() }
        app.buttons["keyboard.delete"].tap()
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Hej åäö12")
        app.buttons["keyboard.shift"].tap()
        app.buttons["keyboard.key.€"].tap()
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Hej åäö12€")
        app.buttons["keyboard.return"].tap()
        capture("30-keyboard-light", app: app)
        app.buttons["Dark"].tap()
        capture("31-keyboard-dark", app: app)
        XCTAssertTrue(app.buttons["keyboard.return"].isHittable)
    }

    func testKeyboardRecordingPreviewAndAccessStates() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "-AppleLanguages", "(sv)"]
        app.launch()
        let record = app.buttons["keyboard.record"]
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        record.tap()
        XCTAssertEqual(record.label, "Stoppa diktering")
        XCTAssertTrue(app.buttons["keyboard.cancel"].exists)
        capture("32-keyboard-recording", app: app)
        app.buttons["keyboard.cancel"].tap()
        XCTAssertEqual(record.label, "Spela in diktering")
        record.tap(); record.tap()
        let insert = app.buttons["keyboard.insert"]
        XCTAssertTrue(insert.waitForExistence(timeout: 3))
        XCTAssertTrue(insert.isHittable)
        capture("33-keyboard-result", app: app)
        insert.tap()
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Vi ses klockan nio.")
        XCTAssertFalse(insert.exists)
        record.tap(); record.tap()
        let keep = app.buttons["keyboard.keep"]
        XCTAssertTrue(keep.waitForExistence(timeout: 3))
        keep.tap()
        XCTAssertFalse(insert.exists)
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Vi ses klockan nio.")
        XCTAssertTrue(record.isEnabled)
        app.buttons["Access"].tap()
        XCTAssertTrue(record.isEnabled)
        record.tap()
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].label.contains("Full åtkomst"))
        app.buttons["keyboard.activationClose"].tap()
        app.buttons["keyboard.key.å"].tap()
        XCTAssertTrue(app.staticTexts["keyboard.output"].label.hasSuffix("å"))
        capture("34-keyboard-no-access", app: app)
        app.buttons["Access"].tap()
        app.buttons["keyboard.end"].tap()
        XCTAssertTrue(record.isEnabled)
        record.tap()
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].label.contains("Starta session"))
        capture("45-keyboard-session-help", app: app)
        app.buttons["keyboard.activationClose"].tap()
        capture("35-keyboard-no-session", app: app)
    }

    func testKeyboardSetupRecoversBlockedClipWithoutDiscardingSilently() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--model-ready-fixture", "--seed-pending-clip", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.setup"].waitForExistence(timeout: 10))
        app.buttons["keyboard.setup"].tap()
        let start = app.buttons["keyboard.session"]
        XCTAssertTrue(start.waitForExistence(timeout: 3))
        XCTAssertFalse(start.isEnabled)
        let recover = app.buttons["keyboard.recoverClip"]
        let discard = app.buttons["keyboard.discardClip"]
        for _ in 0..<5 where !discard.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(recover.isEnabled)
        XCTAssertTrue(discard.isHittable)
        capture("43-keyboard-pending-clip-recovery", app: app)
        discard.tap()
        XCTAssertTrue(app.alerts["Discard unsaved audio?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(discard.exists)
        XCTAssertFalse(start.isEnabled)
        discard.tap()
        app.alerts.buttons["Discard"].tap()
        XCTAssertFalse(discard.exists)
        XCTAssertFalse(recover.exists)
        XCTAssertTrue(start.isEnabled)
        XCTAssertEqual(start.label, "Start session")
    }

    func testKeyboardSetupIsAvailableWithoutAReadyModel() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.setup"].waitForExistence(timeout: 10))
        app.buttons["keyboard.setup"].tap()
        XCTAssertTrue(app.buttons["keyboard.settings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["keyboard.session"].exists)
        XCTAssertFalse(app.buttons["keyboard.session"].isEnabled)
        capture("36-keyboard-setup", app: app)
        app.buttons["Klart"].tap()
        app.buttons["Inställningar"].tap()
        XCTAssertTrue(app.buttons["settings.keyboard"].waitForExistence(timeout: 3))
    }

    func testKeyboardSessionDurationChoicePersistsWithoutStartingMicrophone() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.setup"].waitForExistence(timeout: 10))
        app.buttons["keyboard.setup"].tap()
        let hour = app.buttons["keyboard.duration.60"]
        XCTAssertTrue(hour.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["keyboard.duration.15"].exists)
        let twoHours = app.buttons["keyboard.duration.120"]
        twoHours.tap()
        XCTAssertTrue(twoHours.isSelected)
        XCTAssertFalse(app.buttons["keyboard.session"].isEnabled)
        capture("51-keyboard-long-session", app: app)
        app.terminate()
        app.launch()
        app.buttons["keyboard.setup"].tap()
        XCTAssertTrue(twoHours.waitForExistence(timeout: 3))
        XCTAssertTrue(twoHours.isSelected)
        hour.tap()
        XCTAssertTrue(hour.isSelected)
    }

    func testKeyboardStartLinkOpensSetupAndKeepsMissingModelGate() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.setup"].waitForExistence(timeout: 10))
        app.open(URL(string: "mumla://keyboard/start")!)
        let start = app.buttons["keyboard.session"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(start.isEnabled)
        XCTAssertTrue(app.buttons["keyboard.duration.60"].exists)
        capture("52-keyboard-start-link", app: app)
        app.buttons["Done"].tap()
        app.open(URL(string: "mumla://keyboard")!)
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertEqual(start.label, "Start session")
        XCTAssertFalse(start.isEnabled)
    }

    func testKeyboardControlsFitPortraitAndLandscape() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.record"].waitForExistence(timeout: 10))
        assertKeyboardControlsFit(app)
        app.buttons["keyboard.record"].tap(); app.buttons["keyboard.record"].tap()
        XCTAssertTrue(app.buttons["keyboard.insert"].waitForExistence(timeout: 3))
        assertKeyboardControlsFit(app)
        capture("41-keyboard-portrait-fit", app: app)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            defer { XCUIDevice.shared.orientation = .portrait }
            let rotated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width > app.frame.height }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [rotated], timeout: 5), .completed)
            app.buttons["keyboard.key.h"].tap()
            assertKeyboardControlsFit(app)
            capture("42-keyboard-landscape-fit", app: app)
        }
    }

    func testDictationOnlyKeyboardPreviewHidesLettersAndKeepsInputRow() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "--keyboard-dictation-only", "-AppleLanguages", "(sv)"]
        // iPad supports a landscape launch; the iPhone app keeps its portrait orientation.
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        let record = app.buttons["keyboard.record"]
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        for hidden in ["keyboard.key.h", "keyboard.key.å", "keyboard.key.q", "keyboard.shift", "keyboard.layout",
                       "keyboard.language", "keyboard.autocorrect", "keyboard.suggestion.0"] {
            XCTAssertFalse(app.buttons[hidden].exists, hidden)
        }
        XCTAssertFalse(app.buttons["Next keyboard"].exists)
        assertDictationControlsFit(app)
        capture("53-keyboard-dictation-only", app: app)
        record.tap(); record.tap()
        let insert = app.buttons["keyboard.insert"]
        XCTAssertTrue(insert.waitForExistence(timeout: 3))
        assertDictationControlsFit(app)
        capture("54-keyboard-dictation-only-result", app: app)
        insert.tap()
        let output = app.staticTexts["keyboard.output"]
        XCTAssertEqual(output.label, "Vi ses klockan nio.")
        for hidden in ["keyboard.space", "keyboard.delete"] { XCTAssertFalse(app.buttons[hidden].exists, hidden) }
        record.tap(); record.tap()
        XCTAssertTrue(insert.waitForExistence(timeout: 3)); insert.tap()
        XCTAssertEqual(output.label, "Vi ses klockan nio. Vi ses klockan nio.")
        XCTAssertTrue(app.buttons["keyboard.return"].isHittable)
        app.buttons["Access"].tap()
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
        app.buttons["keyboard.key.h"].tap()
        XCTAssertTrue(output.label.hasSuffix("h"))
        record.tap()
        let message = app.staticTexts["keyboard.activationMessage"]
        XCTAssertTrue(message.waitForExistence(timeout: 3))
        XCTAssertTrue(message.label.contains("Full åtkomst"))
        XCTAssertTrue(app.buttons["keyboard.activationClose"].isHittable)
        capture("55-keyboard-dictation-only-no-access", app: app)
        app.buttons["keyboard.activationClose"].tap()
        assertKeyboardControlsFit(app)
        app.buttons["Access"].tap()
        XCTAssertTrue(app.buttons["keyboard.typingMode"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["keyboard.key.h"].exists)
    }

    func testDictationOnlyKeyboardStatesInLightAndDark() {
        let app = XCUIApplication()
        // Before: the letter keyboard that the extension showed until now.
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 10))
        for appearance in ["Light", "Dark"] {
            app.buttons[appearance].tap()
            capture("60-before-letters-\(appearance.lowercased())", app: app)
        }
        app.terminate()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "--keyboard-dictation-only", "-AppleLanguages", "(en)"]
        app.launch()
        let record = app.buttons["keyboard.record"]
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        for appearance in ["Light", "Dark"] {
            let name = appearance.lowercased()
            app.buttons[appearance].tap()
            XCTAssertEqual(record.label, "Record dictation")
            assertDictationControlsFit(app)
            capture("61-dictation-ready-\(name)", app: app)
            record.tap()
            XCTAssertTrue(app.buttons["keyboard.cancel"].waitForExistence(timeout: 3))
            XCTAssertEqual(record.label, "Stop dictation")
            assertDictationControlsFit(app)
            capture("62-dictation-recording-\(name)", app: app)
            record.tap()
            XCTAssertTrue(app.buttons["keyboard.insert"].waitForExistence(timeout: 3))
            assertDictationControlsFit(app)
            capture("63-dictation-result-\(name)", app: app)
            app.buttons["keyboard.insert"].tap()
            app.buttons["keyboard.end"].tap()
            // Ending the harness session clears its appearance; set it again.
            app.buttons[appearance].tap()
            let status = app.descendants(matching: .any).matching(identifier: "keyboard.status").firstMatch
            expectation(for: NSPredicate(format: "label == %@", "NO SESSION"), evaluatedWith: status)
            waitForExpectations(timeout: 3)
            XCTAssertEqual(record.label, "Enable dictation")
            capture("64-dictation-no-session-\(name)", app: app)
            record.tap()
            let help = app.staticTexts["keyboard.activationMessage"]
            XCTAssertTrue(help.waitForExistence(timeout: 3))
            XCTAssertTrue(help.label.contains("Start session"))
            XCTAssertTrue(help.label.contains("Switch back"))
            XCTAssertEqual(app.staticTexts["keyboard.output"].label, "Vi ses klockan nio.")
            XCTAssertFalse(app.buttons["Next keyboard"].exists)
            app.buttons["keyboard.activationClose"].tap()
            // Without Full Access local typing is automatic; the mic only shows setup steps.
            app.buttons["Access"].tap()
            XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
            XCTAssertEqual(record.label, "Enable dictation")
            record.tap()
            let message = app.staticTexts["keyboard.activationMessage"]
            XCTAssertTrue(message.waitForExistence(timeout: 3))
            XCTAssertTrue(message.label.contains("Full Access"))
            XCTAssertTrue(app.buttons["Next keyboard"].isHittable)
            capture("65-dictation-help-\(name)", app: app)
            app.buttons["keyboard.activationClose"].tap()
            XCTAssertTrue(app.buttons["keyboard.return"].isHittable)
            // Restart the harness session for the next appearance.
            app.terminate(); app.launch()
            XCTAssertTrue(record.waitForExistence(timeout: 10))
        }
    }

    func testKeyboardABCModeKeepsRecorderDefaultAndLocalTypingAvailable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--keyboard-preview", "--keyboard-dictation-only", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["keyboard.typingMode"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["keyboard.key.h"].exists)
        app.buttons["keyboard.typingMode"].tap()
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
        app.buttons["keyboard.key.h"].tap()
        app.buttons["keyboard.key.e"].tap()
        app.buttons["keyboard.delete"].tap()
        app.buttons["keyboard.layout"].tap()
        app.buttons["keyboard.key.1"].tap()
        app.buttons["keyboard.space"].tap()
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "h1 ")
        app.buttons["keyboard.layout"].tap()
        assertKeyboardControlsFit(app)
        capture("66-keyboard-abc-fallback", app: app)
        app.buttons["keyboard.dictationMode"].tap()
        XCTAssertTrue(app.buttons["keyboard.typingMode"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["keyboard.key.h"].exists)
        XCTAssertEqual(app.staticTexts["keyboard.output"].label, "h1 ")
        assertDictationControlsFit(app)
        // Enter typing before rotation: its keys must survive the layout change.
        // Tapping while the iPad's rotation animation is moving ABC can miss the key.
        app.buttons["keyboard.typingMode"].tap()
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
        assertKeyboardControlsFit(app)
        capture("67-keyboard-abc-landscape", app: app)
        app.buttons["keyboard.dictationMode"].tap()
        assertDictationControlsFit(app)
        app.buttons["keyboard.end"].tap()
        app.buttons["keyboard.record"].tap()
        XCTAssertTrue(app.staticTexts["keyboard.activationMessage"].waitForExistence(timeout: 3))
        app.buttons["keyboard.typingMode"].tap()
        XCTAssertTrue(app.buttons["keyboard.key.h"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["keyboard.activationMessage"].exists)
    }

    private func assertDictationControlsFit(_ app: XCUIApplication) {
        for identifier in ["keyboard.record", "keyboard.return"] {
            let key = app.buttons[identifier]
            XCTAssertTrue(key.isHittable, identifier)
            XCTAssertGreaterThanOrEqual(key.frame.minX, 0, identifier)
            XCTAssertLessThanOrEqual(key.frame.maxX, app.frame.maxX, identifier)
            XCTAssertLessThanOrEqual(key.frame.maxY, app.frame.maxY, identifier)
        }
        let enter = app.buttons["keyboard.return"]
        XCTAssertLessThanOrEqual(app.buttons["keyboard.record"].frame.maxY, enter.frame.minY)
        if app.buttons["keyboard.insert"].exists {
            XCTAssertTrue(app.buttons["keyboard.insert"].isHittable)
            XCTAssertTrue(app.buttons["keyboard.keep"].isHittable)
            XCTAssertLessThanOrEqual(app.buttons["keyboard.keep"].frame.maxY, enter.frame.minY)
        }
    }

    private func assertKeyboardControlsFit(_ app: XCUIApplication) {
        let keys = ["keyboard.record", "keyboard.shift", "keyboard.key.q", "keyboard.key.å", "keyboard.key.ä", "keyboard.delete", "keyboard.layout", "keyboard.space", "keyboard.return"]
        for identifier in keys {
            let key = app.buttons[identifier]
            XCTAssertTrue(key.isHittable, identifier)
            XCTAssertGreaterThanOrEqual(key.frame.minX, 0, identifier)
            XCTAssertLessThanOrEqual(key.frame.maxX, app.frame.maxX, identifier)
            XCTAssertLessThanOrEqual(key.frame.maxY, app.frame.maxY, identifier)
        }
        let shift = app.buttons["keyboard.shift"], z = app.buttons["keyboard.key.z"]
        XCTAssertLessThanOrEqual(shift.frame.maxX, z.frame.minX)
        let space = app.buttons["keyboard.space"], enter = app.buttons["keyboard.return"]
        XCTAssertFalse(space.frame.intersects(enter.frame))
        if app.buttons["keyboard.insert"].exists {
            XCTAssertTrue(app.buttons["keyboard.insert"].isHittable)
            XCTAssertTrue(app.buttons["keyboard.keep"].isHittable)
            XCTAssertLessThanOrEqual(app.buttons["keyboard.keep"].frame.maxY, app.buttons["keyboard.key.q"].frame.minY)
        }
    }

    func testAppearanceSelectionPersistsAndSharesWithSheets() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["Inställningar"].waitForExistence(timeout: 10))
        app.buttons["Inställningar"].tap()
        let light = app.buttons["appearance.light"]
        XCTAssertTrue(light.waitForExistence(timeout: 3))
        let keys = ["system", "light", "dark"].map { app.buttons["appearance.\($0)"] }
        for key in keys {
            XCTAssertTrue(key.isHittable)
            XCTAssertGreaterThanOrEqual(key.frame.height, 44)
            XCTAssertGreaterThanOrEqual(key.frame.width, 44)
        }
        XCTAssertLessThanOrEqual(keys[0].frame.maxX, keys[1].frame.minX)
        XCTAssertLessThanOrEqual(keys[1].frame.maxX, keys[2].frame.minX)
        light.tap()
        XCTAssertTrue(light.isSelected)
        XCTAssertFalse(app.buttons["appearance.dark"].isSelected)
        capture("21-light-settings", app: app)
        app.buttons["Klart"].tap()
        capture("22-light-recorder", app: app)
        app.buttons["Historik"].tap()
        capture("23-light-history", app: app)
        app.buttons["Ordlista"].tap()
        capture("24-light-dictionary", app: app)
        app.terminate()
        app.launch()
        app.buttons["Inställningar"].tap()
        XCTAssertTrue(app.buttons["appearance.light"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["appearance.light"].isSelected)
        app.buttons["appearance.dark"].tap()
        XCTAssertTrue(app.buttons["appearance.dark"].isSelected)
        XCTAssertFalse(app.buttons["appearance.light"].isSelected)
        capture("25-dark-settings", app: app)
        app.buttons["Klart"].tap()
        capture("26-dark-recorder", app: app)
        app.terminate()
        app.launch()
        app.buttons["Inställningar"].tap()
        XCTAssertTrue(app.buttons["appearance.dark"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["appearance.dark"].isSelected)
        app.buttons["appearance.system"].tap()
        XCTAssertTrue(app.buttons["appearance.system"].isSelected)
        XCTAssertFalse(app.buttons["appearance.dark"].isSelected)
        app.terminate()
        app.launch()
        app.buttons["Inställningar"].tap()
        XCTAssertTrue(app.buttons["appearance.system"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["appearance.system"].isSelected)
    }

    func testAppearanceKeysFitAtAccessibilityTextSize() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["Settings"].tap()
        let keys = ["system", "light", "dark"].map { app.buttons["appearance.\($0)"] }
        XCTAssertTrue(keys[0].waitForExistence(timeout: 3))
        XCTAssertLessThanOrEqual(keys[0].frame.maxY, keys[1].frame.minY)
        XCTAssertLessThanOrEqual(keys[1].frame.maxY, keys[2].frame.minY)
        for (index, key) in keys.enumerated() {
            XCTAssertTrue(key.isHittable)
            XCTAssertGreaterThanOrEqual(key.frame.height, 44)
            XCTAssertGreaterThanOrEqual(key.frame.minX, app.frame.minX)
            XCTAssertLessThanOrEqual(key.frame.maxX, app.frame.maxX)
            XCTAssertFalse(key.label.contains("..."))
            key.tap()
            assertLatchedKey(index, keys: keys)
        }
        capture("40-appearance-accessibility", app: app)
        keys[0].tap()
    }

    func testNavigationAndDictionaryPersistence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["Inställningar"].waitForExistence(timeout: 10))
        capture("01-dictate", app: app)

        app.buttons["Historik"].tap()
        XCTAssertTrue(app.textFields["Sök dikteringar"].waitForExistence(timeout: 3))
        capture("02-history", app: app)
        app.buttons["Ordlista"].tap()
        app.buttons["Lägg till ord"].tap()
        app.textFields["Ersätt"].tap()
        app.textFields["Ersätt"].typeText("Kubernetis")
        app.textFields["Med"].tap()
        app.textFields["Med"].typeText("Kubernetes")
        capture("15-add-word", app: app)
        app.buttons["Spara"].tap()
        XCTAssertTrue(app.staticTexts["Kubernetes"].waitForExistence(timeout: 3))
        capture("03-dictionary", app: app)
        app.terminate()

        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(sv)"]
        app.launch()
        app.buttons["Ordlista"].tap()
        XCTAssertTrue(app.staticTexts["Kubernetes"].waitForExistence(timeout: 3))
        app.buttons["Ta bort Kubernetes"].tap()
        XCTAssertTrue(app.buttons["dictionary.undo"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Kubernetes"].exists)
        app.buttons["dictionary.undo"].tap()
        XCTAssertTrue(app.staticTexts["Kubernetes"].waitForExistence(timeout: 3))
        app.buttons["Ta bort Kubernetes"].tap()
        XCTAssertTrue(app.buttons["dictionary.undo"].waitForExistence(timeout: 3))

        app.buttons["Inställningar"].tap()
        XCTAssertTrue(app.staticTexts["Språkmodell"].waitForExistence(timeout: 3))
        capture("04-settings", app: app)
        let haptics = app.switches["Haptisk återkoppling"]
        setSwitch(haptics, enabled: false)
        app.buttons["Klart"].tap()
        app.terminate()
        app.launch()
        app.buttons["Inställningar"].tap()
        let restoredHaptics = app.switches["Haptisk återkoppling"]
        XCTAssertTrue(restoredHaptics.waitForExistence(timeout: 3))
        XCTAssertEqual(restoredHaptics.value as? String, "0")
        setSwitch(restoredHaptics, enabled: true)
        app.buttons["Klart"].tap()
    }

    func testLargeTextAndEnglish() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Dictionary"].tap()
        XCTAssertTrue(app.buttons["Add word"].waitForExistence(timeout: 3))
        capture("05-large-text", app: app)
    }

    func testLatestTranscriptInlineActions() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-AppleLanguages", "(sv)"]
        app.launch()
        let preview = app.staticTexts["latestTranscript.preview"]
        let copy = app.buttons["latestTranscript.copy"]
        let share = app.buttons["latestTranscript.share"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        XCTAssertEqual(preview.label, "Vi bestämde att…")
        XCTAssertTrue(copy.isHittable)
        XCTAssertTrue(share.isHittable)
        preview.tap()
        XCTAssertFalse(app.textViews["transcript.text"].exists)
        copy.tap()
        XCTAssertEqual(copy.value as? String, "Kopierat")
        capture("06-latest-transcript", app: app)
        share.tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 5))
        let shared = app.otherElements["LP.CaptionBar.BottomCaption"].label
        XCTAssertTrue(shared.hasPrefix("Vi bestämde att börja med den svenska versionen"))
        XCTAssertTrue(shared.hasSuffix("planera nästa steg tillsammans."))
        let systemCopy = app.cells.matching(NSPredicate(format: "label IN %@", ["Copy", "Kopiera"])).firstMatch
        XCTAssertTrue(systemCopy.waitForExistence(timeout: 5))
        capture("07-share-transcript", app: app)
        systemCopy.tap()
        app.buttons["showLatestTranscript"].tap()
        XCTAssertTrue(app.textViews["transcript.text"].waitForExistence(timeout: 3))
        capture("16-transcript-detail", app: app)
    }

    func testLatestTranscriptLargeText() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-AppleLanguages", "(en)", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        let copy = app.buttons["latestTranscript.copy"]
        let share = app.buttons["latestTranscript.share"]
        XCTAssertTrue(copy.waitForExistence(timeout: 3))
        XCTAssertTrue(copy.isHittable)
        XCTAssertTrue(share.isHittable)
        XCTAssertFalse(copy.frame.intersects(share.frame))
        let preview = app.staticTexts["latestTranscript.preview"]
        XCTAssertLessThanOrEqual(preview.frame.height, 44)
        XCTAssertLessThanOrEqual(preview.frame.maxX, copy.frame.minX)
        capture("08-latest-transcript-large-text", app: app)
    }

    func testStereoTabsLatchOneAtATime() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(sv)"]
        app.launch()
        let names = ["dictate", "history", "dictionary"]
        let keys = names.map { app.buttons["tab.\($0)"] }
        XCTAssertTrue(keys[0].waitForExistence(timeout: 10))
        let frames = keys.map(\.frame)
        assertLatchedKey(0, keys: keys)
        capture("09-stereo-dictate", app: app)

        keys[1].tap()
        assertLatchedKey(1, keys: keys)
        XCTAssertTrue(app.textFields["Sök dikteringar"].exists)
        capture("10-stereo-history", app: app)
        keys[2].tap()
        assertLatchedKey(2, keys: keys)
        XCTAssertTrue(app.buttons["Lägg till ord"].exists)
        capture("11-stereo-dictionary", app: app)

        keys[2].tap()
        assertLatchedKey(2, keys: keys)
        keys[1].press(forDuration: 0.15, thenDragTo: app.buttons["Inställningar"])
        assertLatchedKey(2, keys: keys)
        keys[0].tap()
        assertLatchedKey(0, keys: keys)
        for (key, original) in zip(keys, frames) {
            XCTAssertEqual(key.frame.minY, original.minY, accuracy: 1)
            XCTAssertEqual(key.frame.height, original.height, accuracy: 1)
            XCTAssertGreaterThanOrEqual(key.frame.height, 44)
        }
    }

    func testSelectedWordCorrectionAndPersistence() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-correction", "-AppleLanguages", "(sv)"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        let preview = app.textViews["transcript.text"]
        openCorrection(in: preview, app: app)
        XCTAssertFalse(app.buttons["correction.save"].isEnabled)
        app.textFields["correction.replacement"].typeText("Kubernetes")
        capture("12-correct-word", app: app)
        app.buttons["correction.save"].tap()
        let corrected = "Kubernetes fungerar. Vi använder Kubernetis varje dag."
        XCTAssertTrue(preview.waitForExistence(timeout: 3))
        XCTAssertEqual(preview.value as? String, corrected)
        app.buttons["transcript.copy"].tap()
        app.buttons["transcript.share"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["LP.CaptionBar.BottomCaption"].label, corrected)
        app.cells.matching(NSPredicate(format: "label IN %@", ["Copy", "Kopiera"])).firstMatch.tap()
        app.buttons["Klart"].tap()
        app.buttons["tab.dictionary"].tap()
        XCTAssertTrue(app.staticTexts["Kubernetes"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Kubernetis"].exists)
        capture("13-learned-word", app: app)
        app.terminate()

        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(sv)"]
        app.launch()
        app.buttons["tab.history"].tap()
        app.buttons.containing(.staticText, identifier: corrected).firstMatch.tap()
        let detail = app.textViews["transcript.text"]
        XCTAssertTrue(detail.waitForExistence(timeout: 3))
        XCTAssertEqual(detail.value as? String, corrected)
        openCorrection(in: detail, app: app)
        app.textFields["correction.replacement"].typeText("Cancelled")
        app.buttons["correction.cancel"].tap()
        XCTAssertEqual(detail.value as? String, corrected)
        openCorrection(in: detail, app: app)
        app.textFields["correction.replacement"].typeText("Kube")
        app.buttons["correction.save"].tap()
        XCTAssertEqual(detail.value as? String, "Kube fungerar. Vi använder Kubernetis varje dag.")
        app.buttons["Klart"].tap()
        app.buttons["tab.dictionary"].tap()
        XCTAssertTrue(app.staticTexts["Kube"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Cancelled"].exists)
    }

    func testCorrectionLargeTextAndEnglish() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-correction", "-AppleLanguages", "(en)", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["showLatestTranscript"].waitForExistence(timeout: 10))
        app.buttons["showLatestTranscript"].tap()
        let preview = app.textViews["transcript.text"]
        openCorrection(in: preview, app: app, title: "Correct word")
        let field = app.textFields["correction.replacement"]
        field.typeText("two words")
        XCTAssertFalse(app.buttons["correction.save"].isEnabled)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 9) + "Kubernetes")
        XCTAssertTrue(app.buttons["correction.save"].isEnabled)
        capture("14-correction-large-text", app: app)
        app.buttons["correction.save"].tap()
        XCTAssertEqual(preview.value as? String, "Kubernetes fungerar. Vi använder Kubernetis varje dag.")
    }

    func testRecorderIsFixedInPortraitAndLandscape() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--seed-transcript", "-AppleLanguages", "(sv)"]
        app.launch()
        let preview = app.staticTexts["latestTranscript.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        let before = preview.frame
        XCTAssertEqual(app.scrollViews.count, 0)
        app.swipeUp()
        XCTAssertEqual(preview.frame.minY, before.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["latestTranscript.copy"].isHittable)
        XCTAssertTrue(app.buttons["latestTranscript.share"].isHittable)
        XCTAssertLessThan(preview.frame.maxY, app.buttons["tab.dictate"].frame.minY)
        capture("17-fixed-recorder", app: app)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            defer { XCUIDevice.shared.orientation = .portrait }
            let rotated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width > app.frame.height }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [rotated], timeout: 5), .completed)
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertTrue(app.buttons["latestTranscript.copy"].waitForExistence(timeout: 3))
            XCTAssertEqual(app.scrollViews.count, 0)
            XCTAssertTrue(app.buttons["latestTranscript.copy"].isHittable)
            XCTAssertTrue(app.buttons["latestTranscript.share"].isHittable)
            capture("18-landscape-recorder", app: app)
        }
    }

    func testAboutCreditsAndBundledNotice() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["Settings"].tap()
        let about = app.buttons["settings.about"]
        for _ in 0..<6 {
            if about.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(about.isHittable)
        about.tap()
        XCTAssertTrue(app.staticTexts["Pianissimo-sv"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Klang AI AB"].exists)
        capture("19-about", app: app)
        let notice = app.buttons["about.notice.Pianissimo-attribution"]
        for _ in 0..<12 {
            if notice.isHittable { break }
            app.scrollViews["about.content"].swipeUp()
        }
        XCTAssertTrue(notice.isHittable)
        notice.tap()
        let text = app.staticTexts["about.notice.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 3))
        XCTAssertTrue(text.label.contains("Klang Pianissimo"))
        XCTAssertTrue(text.label.contains("Creative Commons Attribution 4.0"))
        XCTAssertTrue(text.label.contains("NVIDIA Parakeet"))
        capture("20-bundled-notice", app: app)
    }

    private func openCorrection(in text: XCUIElement, app: XCUIApplication, title: String = "Rätta ord") {
        XCTAssertTrue(text.waitForExistence(timeout: 3))
        text.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 40, dy: 12)).doubleTap()
        let action = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 3))
        action.tap()
        XCTAssertTrue(app.textFields["correction.replacement"].waitForExistence(timeout: 3))
        let keyboardIntro = app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"]
        if keyboardIntro.exists { keyboardIntro.tap() }
    }

    private func assertLatchedKey(_ index: Int, keys: [XCUIElement]) {
        for (position, key) in keys.enumerated() {
            XCTAssertEqual(key.isSelected, position == index)
        }
    }

    private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func setSwitch(_ control: XCUIElement, enabled: Bool) {
        let value = enabled ? "1" : "0"
        XCTAssertTrue(control.waitForExistence(timeout: 3))
        if control.value as? String != value {
            // SwiftUI exposes the entire Form row as a switch on iPad.
            control.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
                .withOffset(CGVector(dx: -25, dy: 0)).tap()
        }
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 3), .completed)
    }
}
