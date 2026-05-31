import XCTest

final class GAIAUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testGAIALabelVisible() {
        XCTAssertTrue(
            app.staticTexts["GAIA"].waitForExistence(timeout: 5)
        )
    }

    func testBiomeLabelExists() {
        XCTAssertTrue(
            app.staticTexts["biomeLabel"].waitForExistence(timeout: 5)
        )
    }

    func testSaveButtonExists() {
        XCTAssertTrue(
            app.buttons["saveButton"].waitForExistence(timeout: 5)
        )
    }
}
