import XCTest

final class AIFileSortingUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testNavigation() throws {
        let app = XCUIApplication()
        app.launch()

        // Verify Dashboard is the initial view
        XCTAssertTrue(app.staticTexts["Dashboard"].exists)
        
        // Navigate to History
        let historyLink = app.buttons["History"]
        if historyLink.exists {
            historyLink.click()
            XCTAssertTrue(app.staticTexts["Full History"].exists)
        }
        
        // Navigate back to Dashboard
        let dashboardLink = app.buttons["Dashboard"]
        if dashboardLink.exists {
            dashboardLink.click()
            XCTAssertTrue(app.staticTexts["Dashboard"].exists)
        }
    }
}
