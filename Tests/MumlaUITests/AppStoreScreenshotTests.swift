import XCTest

/// Real app surfaces with local sample data. No microphone, network or purchases.
@MainActor
final class AppStoreScreenshotTests: XCTestCase {
    func testCurrentStoreSurfacesInBothLanguages() {
        XCUIDevice.shared.orientation = .portrait
        for language in ["sv", "en"] {
            let app = XCUIApplication()
            app.launchArguments = [
                "--ui-testing", "--reset-ui-data", "--seed-transcript", "--seed-voice-notes",
                "--model-ready-fixture", "-mumla.appearance", "light",
                "-AppleLanguages", "(\(language))"
            ]
            app.launch()
            let swedish = language == "sv"
            let settings = app.buttons[swedish ? "Inställningar" : "Settings"]
            XCTAssertTrue(settings.waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["latestTranscript.copy"].isHittable)
            capture("store-\(language)-01-recorder-light", app)

            app.buttons[swedish ? "Historik" : "History"].tap()
            XCTAssertTrue(app.textFields[swedish ? "Sök dikteringar" : "Search dictations"].waitForExistence(timeout: 5))
            capture("store-\(language)-02-history", app)

            app.buttons["tab.voiceNotes"].tap()
            XCTAssertTrue(app.buttons["voiceNotes.note"].firstMatch.waitForExistence(timeout: 5))
            capture("store-\(language)-03-voice-notes", app)

            app.buttons[swedish ? "Ordlista" : "Dictionary"].tap()
            app.buttons[swedish ? "Lägg till ord" : "Add word"].tap()
            app.textFields[swedish ? "Ersätt" : "Replace"].tap()
            app.textFields[swedish ? "Ersätt" : "Replace"].typeText("Kubernetis")
            app.textFields[swedish ? "Med" : "With"].tap()
            app.textFields[swedish ? "Med" : "With"].typeText("Kubernetes")
            app.buttons[swedish ? "Spara" : "Save"].tap()
            XCTAssertTrue(app.staticTexts["Kubernetes"].waitForExistence(timeout: 5))
            capture("store-\(language)-04-dictionary", app)

            settings.tap()
            app.buttons["appearance.dark"].tap()
            app.buttons[swedish ? "Klart" : "Done"].tap()
            app.buttons[swedish ? "Diktera" : "Dictate"].tap()
            XCTAssertTrue(app.buttons["latestTranscript.copy"].waitForExistence(timeout: 5))
            capture("store-\(language)-05-recorder-dark", app)
            app.terminate()
        }
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
