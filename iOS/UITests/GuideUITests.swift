import XCTest

/// How it works is a picture guide: Settings › How it works shows the guide with its first picture, and a tap shows it bigger.
final class GuideUITests: XCTestCase {
    func testHowItWorksShowsPictureGuide() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest"]
        app.launch()
        app.buttons["settings.button"].tap()
        app.buttons["settings.how"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["guide.how"].waitForExistence(timeout: 10))
        shot("guide")
        let picture = app.buttons["guide.picture.guide-send"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 5))
        picture.tap()
        XCTAssertTrue(app.buttons["guide.viewer.done"].waitForExistence(timeout: 5))
        shot("viewer")
    }

    /// For looking only: with GUIDE_SHOT_DIR set (TEST_RUNNER_GUIDE_SHOT_DIR), the screen is saved there as a PNG.
    private func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["GUIDE_SHOT_DIR"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }
}

/// 0.51: a text is typed in a box above the keyboard, Return makes a new line, and Done puts it on the picture.
final class MarkTextUITests: XCTestCase {
    func testTextBoxTakesTwoLines() {
        let app = XCUIApplication()
        app.launchArguments = ["-hoDemo", "-hoDemoMark", "-hoTool", "text"]
        app.launch()
        XCTAssertTrue(app.buttons["mark.tool.text"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["mark.undo"].isEnabled)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.42)).tap()
        let field = app.descendants(matching: .any)["mark.text.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("One\nTwo")
        XCTAssertEqual(field.value as? String, "One\nTwo")
        app.buttons["mark.text.done"].tap()
        XCTAssertTrue(app.buttons["mark.tool.text"].waitForExistence(timeout: 5))
        XCTAssertFalse(field.exists)
        XCTAssertTrue(app.buttons["mark.undo"].isEnabled)
    }
}
