import XCTest

@MainActor
final class CoffeeTipUITests: XCTestCase {
    func testUnconfiguredSupportIsHiddenInNormalApp() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        let about = app.buttons["settings.about"]
        for _ in 0..<4 where !about.isHittable { app.swipeUp() }
        XCTAssertTrue(about.isHittable)
        XCTAssertFalse(app.buttons["settings.support"].exists)
        capture("coffee-unconfigured-hidden", app)
    }

    func testClassicSupportSheetAndSuccessfulTip() {
        let app = launch()
        openSupport(app)
        XCTAssertTrue(app.buttons["support.tip.coffee"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["support.tip.coffee"].label.contains("19 kr"))
        capture("coffee-classic-light", app)
        app.buttons["support.tip.coffee"].tap()
        XCTAssertTrue(app.staticTexts["support.notice"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["support.notice"].label.contains("Thank you"))
        XCTAssertTrue(app.buttons["support.tip.fika"].isEnabled)
        capture("coffee-thanks", app)
        app.buttons["support.close"].tap()
        XCTAssertTrue(app.buttons["settings.support"].waitForExistence(timeout: 5))
    }

    func testUnavailableAndOfflineStatesHaveRetryWithoutPurchaseButtons() {
        for argument in ["--coffee-tips-unavailable", "--coffee-tips-offline"] {
            let app = launch(extra: [argument])
            openSupport(app)
            XCTAssertTrue(app.staticTexts["support.unavailable"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["support.tip.coffee"].exists)
            XCTAssertTrue(app.buttons["support.retry"].isHittable)
            app.buttons["support.retry"].tap()
            XCTAssertTrue(app.staticTexts["support.unavailable"].waitForExistence(timeout: 5))
            capture(argument, app)
            app.terminate()
        }
    }

    func testPendingPurchaseAndRestrictedPaymentsDisableAllTips() {
        let app = launch(extra: ["--coffee-tips-pending"])
        openSupport(app)
        app.buttons["support.tip.round"].tap()
        XCTAssertTrue(app.staticTexts["support.notice"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["support.notice"].label.contains("awaiting approval"))
        XCTAssertFalse(app.buttons["support.tip.coffee"].isEnabled)
        XCTAssertTrue(app.buttons["support.close"].isEnabled)
        capture("coffee-pending", app)
        app.buttons["support.close"].tap()
        app.buttons["settings.support"].tap()
        XCTAssertTrue(app.staticTexts["support.earlier-request-warning"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["support.tip.coffee"].isEnabled)
        XCTAssertFalse(app.staticTexts["support.notice"].exists)
        capture("coffee-reopened-pending-warning", app)
        app.terminate()
        let restricted = launch(extra: ["--coffee-tips-restricted"])
        openSupport(restricted)
        XCTAssertTrue(restricted.staticTexts["support.restricted"].waitForExistence(timeout: 5))
        XCTAssertFalse(restricted.buttons["support.tip.coffee"].isEnabled)
    }

    func testCancellationAndFailedPaymentDoNotShowThanksOrRetryAutomatically() {
        let cancelled = launch(extra: ["--coffee-tips-cancelled"])
        openSupport(cancelled)
        cancelled.buttons["support.tip.coffee"].tap()
        let enabled = NSPredicate(format: "enabled == true")
        expectation(for: enabled, evaluatedWith: cancelled.buttons["support.tip.coffee"])
        waitForExpectations(timeout: 5)
        XCTAssertFalse(cancelled.staticTexts["support.notice"].exists)
        cancelled.terminate()
        let failed = launch(extra: ["--coffee-tips-failed"])
        openSupport(failed)
        failed.buttons["support.tip.fika"].tap()
        XCTAssertTrue(failed.staticTexts["support.notice"].waitForExistence(timeout: 5))
        XCTAssertTrue(failed.staticTexts["support.notice"].label.contains("couldn't be completed"))
        XCTAssertTrue(failed.buttons["support.tip.fika"].isEnabled)
        capture("coffee-failed", failed)
    }

    func testLegacyNativePreferenceShowsClassicAtAccessibilityTextSize() {
        let app = launch(extra: ["-mumla.interfaceStyle", "native", "-mumla.appearance", "dark",
                                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"], language: "sv")
        openSupport(app)
        let coffee = app.buttons["support.tip.coffee"]
        XCTAssertTrue(coffee.waitForExistence(timeout: 5))
        XCTAssertTrue(coffee.label.contains("En kaffe"))
        XCTAssertGreaterThanOrEqual(coffee.frame.height, 44)
        XCTAssertLessThanOrEqual(coffee.frame.maxX, app.frame.maxX)
        XCTAssertTrue(app.buttons["support.close"].isHittable)
        capture("coffee-classic-migration-accessibility-top", app)
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(app.buttons["support.tip.round"].isHittable)
        capture("coffee-classic-migration-swedish-accessibility", app)
    }

    func testClassicDarkAndLightSupportLayouts() {
        for (skin, appearance, language) in [("classic", "dark", "sv"), ("classic", "light", "en")] {
            let app = launch(extra: ["-mumla.interfaceStyle", skin, "-mumla.appearance", appearance], language: language)
            openSupport(app)
            let coffee = app.buttons["support.tip.coffee"]
            XCTAssertTrue(coffee.waitForExistence(timeout: 5))
            XCTAssertTrue(coffee.isHittable)
            XCTAssertTrue(app.buttons["support.tip.round"].isHittable)
            XCTAssertLessThanOrEqual(coffee.frame.maxX, app.frame.maxX)
            XCTAssertGreaterThanOrEqual(coffee.frame.height, 44)
            capture("coffee-\(skin)-\(appearance)", app)
            app.terminate()
        }
    }

    private func launch(extra: [String] = [], language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--reset-ui-style", "--coffee-tips-fixture",
                               "-AppleLanguages", "(\(language))"] + extra
        app.launch()
        return app
    }

    private func openSupport(_ app: XCUIApplication) {
        let settings = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@ OR label == %@",
                                                        "settings.open", "Settings", "Inställningar")).firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let support = app.buttons["settings.support"]
        for _ in 0..<5 where !support.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(support.isHittable)
        support.tap()
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
