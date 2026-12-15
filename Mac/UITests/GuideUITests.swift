import XCTest

/// How it works is a picture guide: the Hand Over side shows its first picture (Settings, General), and a click shows it bigger with Done.
final class GuideUITests: XCTestCase {
    func testHowItWorksShowsPictureGuide() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestGuide"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["guide.how"].waitForExistence(timeout: 15))
        shot("guide")
        let picture = app.buttons["guide.picture.guide-mac-settings"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 5))
        picture.click()
        XCTAssertTrue(app.buttons["guide.viewer.done"].waitForExistence(timeout: 5))
        shot("viewer")
        app.terminate()
    }

    /// For looking only: with GUIDE_SHOT_DIR set (TEST_RUNNER_GUIDE_SHOT_DIR), the screen is saved there as a PNG.
    private func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["GUIDE_SHOT_DIR"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }
}
