import Foundation
@testable import MumlaCore
import XCTest

final class DictationStyleTests: XCTestCase {
    func testLegacyFormattingSwitchMigratesToModes() throws {
        let on = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"formatDictationBeforePasting":true}"#.utf8))
        XCTAssertEqual(on.dictationStyle, .clean)
        XCTAssertTrue(on.formatDictationBeforePasting)
        let off = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"formatDictationBeforePasting":false}"#.utf8))
        XCTAssertEqual(off.dictationStyle, .original)
        let empty = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(empty.dictationStyle, .original)
        XCTAssertEqual(empty.appDictationStyles, [:])
    }

    func testModesRoundTripAndKeepTheLegacyKeyForOlderBuilds() throws {
        let settings = AppSettings(dictationStyle: .email, appDictationStyles: ["com.apple.mail": .email, "com.tinyspeck.slackmacgap": .message])
        let data = try JSONEncoder().encode(settings)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["formatDictationBeforePasting"] as? Bool, true)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data), settings)
    }

    func testUnknownModesFromNewerBuildsFallBackToOriginal() throws {
        let json = #"{"dictationStyle":"poem","appDictationStyles":{"com.example":"haiku","com.apple.mail":"email"}}"#
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertEqual(settings.dictationStyle, .original)
        XCTAssertEqual(settings.appDictationStyles["com.apple.mail"], .email)
        XCTAssertEqual(settings.appDictationStyles["com.example"], .original)
    }

    func testAppModeOverridesTheDefault() {
        let settings = AppSettings(dictationStyle: .clean, appDictationStyles: ["com.tinyspeck.slackmacgap": .message])
        XCTAssertEqual(settings.dictationStyle(forApp: "com.tinyspeck.slackmacgap"), .message)
        XCTAssertEqual(settings.dictationStyle(forApp: "com.apple.TextEdit"), .clean)
        XCTAssertEqual(settings.dictationStyle(forApp: nil), .clean)
    }

    func testLegacySwitchSetterKeepsARewritingMode() {
        var settings = AppSettings(dictationStyle: .message)
        settings.formatDictationBeforePasting = true
        XCTAssertEqual(settings.dictationStyle, .message)
        settings.formatDictationBeforePasting = false
        XCTAssertEqual(settings.dictationStyle, .original)
        settings.formatDictationBeforePasting = true
        XCTAssertEqual(settings.dictationStyle, .clean)
    }

    func testOnlyMessageAndEmailRewriteWords() {
        XCTAssertEqual(DictationStyle.allCases.filter(\.rewritesWords), [.message, .email])
        XCTAssertEqual(DictationStyle.allCases.filter { !$0.usesTextModel }, [.original])
    }
}

final class TranscriptRewritePolicyTests: XCTestCase {
    func testAcceptsFillerRemovalAndGrammarFixes() {
        XCTAssertTrue(TranscriptRewritePolicy.accepts(
            original: "eh hej jag tänkte att vi kanske typ kan ses ses imorgon klockan 10",
            rewritten: "Hej! Jag tänkte att vi kanske kan ses imorgon klockan 10."))
        XCTAssertTrue(TranscriptRewritePolicy.accepts(
            original: "hi Sara um so the the report is ready I will send it by Friday thanks Simon",
            rewritten: "Hi Sara,\n\nThe report is ready. I will send it by Friday.\n\nThanks,\nSimon"))
    }

    func testRejectsChangedNumbersLinksAndNames() {
        let original = "vi betalar 3,5 miljoner till Simon senast 14:30 se www.example.com"
        for rewrite in [
            "Vi betalar 35 miljoner till Simon senast 14:30, se www.example.com.",
            "Vi betalar 3,5 miljoner till Sara senast 14:30, se www.example.com.",
            "Vi betalar 3,5 miljoner till Simon senast 15:30, se www.example.com.",
            "Vi betalar 3,5 miljoner till Simon senast 14:30, se www.example.org.",
            "Vi betalar tre komma fem miljoner till Simon senast 14:30, se www.example.com."
        ] {
            XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: rewrite), rewrite)
        }
    }

    func testRejectsChangedNegation() {
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: "vi kan ses imorgon", rewritten: "Vi kan inte ses imorgon."))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: "I can't make it today", rewritten: "I can make it today."))
        XCTAssertTrue(TranscriptRewritePolicy.accepts(original: "um I don't think so", rewritten: "I don't think so."))
    }

    func testRejectsInventedContentMarkupAndRunaways() {
        let original = "mötet är flyttat till torsdag"
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original,
            rewritten: "Mötet är flyttat till torsdag. Kom ihåg att ta med budgetrapporten och presentationen för styrelsen."))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: "**Mötet** är flyttat till torsdag."))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: "# Möte\nMötet är flyttat till torsdag."))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: "\"Mötet är flyttat till torsdag.\""))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: "Ok."))
        XCTAssertFalse(TranscriptRewritePolicy.accepts(original: original, rewritten: String(repeating: "Mötet är flyttat. ", count: 20)))
        XCTAssertTrue(TranscriptRewritePolicy.accepts(original: original, rewritten: "Mötet är flyttat till torsdag."))
    }

    func testFindsNamesInsideSentencesOnly() {
        XCTAssertEqual(TranscriptRewritePolicy.names(in: "Hej Anna. Vi ses i Göteborg med Erik"), ["Anna", "Göteborg", "Erik"])
    }
}
