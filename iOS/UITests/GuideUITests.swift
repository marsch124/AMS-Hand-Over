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

/// 0.52: a note is typed from the Note button and then shows above the tools, as it will be printed under the picture.
final class MarkNoteUITests: XCTestCase {
    func testNoteIsTypedAndShown() {
        let app = XCUIApplication()
        app.launchArguments = ["-hoDemo", "-hoDemoMark"]
        app.launch()
        let chip = app.buttons["mark.note"]
        XCTAssertTrue(chip.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["mark.note.preview"].exists)
        chip.tap()
        let field = app.descendants(matching: .any)["mark.note.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("Why 161.30?\nRows add up to 141.40")
        app.buttons["mark.note.done"].tap()
        let preview = app.buttons["mark.note.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertTrue(preview.label.contains("Why 161.30?"))
        XCTAssertTrue(app.buttons["mark.undo"].isEnabled)
    }
}

/// 0.53: an arrow drawn and held at its end is straight (its Straighten button has nothing to do);
/// an arrow drawn without resting is curved.
final class MarkArrowHoldUITests: XCTestCase {
    func testHoldingAtTheEndMakesTheArrowStraight() {
        let app = XCUIApplication()
        app.launchArguments = ["-hoDemo", "-hoDemoMark"]
        app.launch()
        let arrow = app.buttons["mark.tool.arrow"]
        XCTAssertTrue(arrow.waitForExistence(timeout: 15))
        arrow.tap()
        let win = app.windows.firstMatch
        let a = win.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.30))
        let b = win.coordinate(withNormalizedOffset: CGVector(dx: 0.70, dy: 0.42))
        a.press(forDuration: 0.1, thenDragTo: b, withVelocity: .default, thenHoldForDuration: 1.2)
        let straighten = app.buttons["mark.straighten"]
        XCTAssertTrue(straighten.waitForExistence(timeout: 5))
        XCTAssertFalse(straighten.isEnabled, "held at the end: the arrow is straight already")

        let c = win.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.50))
        let d = win.coordinate(withNormalizedOffset: CGVector(dx: 0.70, dy: 0.60))
        c.press(forDuration: 0.1, thenDragTo: d, withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(straighten.waitForExistence(timeout: 5))
        XCTAssertTrue(straighten.isEnabled, "not held: the arrow is curved")
    }
}
