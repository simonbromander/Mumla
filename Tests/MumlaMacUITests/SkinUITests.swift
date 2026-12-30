import XCTest

@MainActor
final class SkinUITests: XCTestCase {
    func testRetiredNativeStyleKeepsClassicAppearanceAndMeetingHistory() {
        let app = XCUIApplication()
        app.launchArguments = ["--meeting-ui-testing", "--reset-ui-data", "--seed-meeting", "-mumla.interfaceStyle", "native", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].click()
        app.buttons["appearance.dark"].click()
        XCTAssertFalse(app.radioButtons["style.native"].exists)
        XCTAssertFalse(app.segmentedControls["settings.interface-style"].exists)
        XCTAssertTrue(app.buttons["appearance.dark"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.dark"].isSelected)
        app.buttons["Meetings"].click()
        XCTAssertTrue(app.staticTexts["meeting.document.title"].waitForExistence(timeout: 5))
        app.buttons["Settings"].click()
        app.buttons["appearance.system"].click()
    }
}
