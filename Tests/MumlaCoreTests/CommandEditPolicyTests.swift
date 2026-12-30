import MumlaCore
import XCTest

final class CommandEditPolicyTests: XCTestCase {
    func testAcceptsEditsThatChangeWordsOrLanguage() {
        XCTAssertTrue(CommandEditPolicy.accepts(selection: "Thanks for the update, I'll look at it tomorrow.",
                                                edited: "Tack för uppdateringen, jag tittar på det i morgon."))
        XCTAssertTrue(CommandEditPolicy.accepts(selection: "vi ses imorgon", edited: "Visst, vi ses i morgon!"))
        XCTAssertTrue(CommandEditPolicy.accepts(selection: "köp mjölk, hämta paket", edited: "- Köp mjölk\n- Hämta paket"))
    }

    func testRejectsEmptyOrFarTooLongOutput() {
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "hej", edited: "  "))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "", edited: "hej"))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "hej", edited: String(repeating: "a", count: 700)))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: String(repeating: "a", count: 3_001), edited: "a"))
    }

    func testRejectsCommentsMarkupAndPromptLeaks() {
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "Here is the shorter version: Vi ses."))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "Kortare version:\nVi ses."))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "Här är texten – vi ses."))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "```\nVi ses.\n```"))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "\"Vi ses.\""))
        XCTAssertFalse(CommandEditPolicy.accepts(selection: "Vi ses i morgon.", edited: "{\"selected_text\":\"Vi ses.\"}"))
        XCTAssertTrue(CommandEditPolicy.accepts(selection: "\"Hej\", sa hon.", edited: "\"Hej då\", sa hon."))
        XCTAssertTrue(CommandEditPolicy.accepts(selection: "Här är planen.", edited: "Här är planen för veckan."))
    }

    func testRestoresSpacesAndLineBreaksAroundTheSelection() {
        XCTAssertEqual(CommandEditPolicy.restoringEdges(of: "  vi ses imorgon\n", to: "Vi ses i morgon."), "  Vi ses i morgon.\n")
        XCTAssertEqual(CommandEditPolicy.restoringEdges(of: "hej", to: " Hej! "), "Hej!")
    }
}

final class CommandHistoryTests: XCTestCase {
    func testCommandEditKeepsTheSelectionAsOriginal() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = DictationHistoryStore(directory: directory)
        let record = DictationRecord(text: "jag kan inte komma", language: .swedish)
        _ = try store.append(record)
        let updated = try store.applyCommandEdit(recordID: record.id, selection: record.text, editedText: "I cannot come.")
        XCTAssertEqual(updated.first?.text, "I cannot come.")
        XCTAssertEqual(updated.first?.originalText, "jag kan inte komma")
        XCTAssertThrowsError(try store.applyCommandEdit(recordID: record.id, selection: "jag kan inte komma", editedText: "x"))
    }
}

final class CommandGestureTests: XCTestCase {
    func testEligiblePressEndsOnReleaseOrInterrupt() {
        var gesture = DictationHotkeyGesture()
        XCTAssertFalse(gesture.isEligiblePress)
        _ = gesture.press(at: 0, eligible: true)
        XCTAssertTrue(gesture.isEligiblePress)
        _ = gesture.interrupt()
        XCTAssertFalse(gesture.isEligiblePress)
        _ = gesture.release(at: 0.1)
        _ = gesture.press(at: 1, eligible: false)
        XCTAssertFalse(gesture.isEligiblePress)
    }
}
