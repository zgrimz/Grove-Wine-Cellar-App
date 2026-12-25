import XCTest

/// Drives the app's main flows end to end, against an empty in-memory store.
final class CellarFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // A fresh, empty cellar for every test, and nothing written to the simulator's real store.
        app.launchArguments = ["--in-memory-store"]
        app.launch()
    }

    // MARK: Helpers

    /// The first element whose accessibility label contains `text`. List rows combine their
    /// contents into one element, so a wine's row is found by its name.
    private func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text))
            .firstMatch
    }

    private func waitFor(_ element: XCUIElement, _ description: String,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "\(description) should appear",
                      file: file, line: line)
    }

    /// Wait for an element that may be further down a form or list. Those build their rows as
    /// they scroll into view, so a row below the fold doesn't exist until it is scrolled to.
    private func scrollTo(_ element: XCUIElement, _ description: String,
                          file: StaticString = #filePath, line: UInt = #line) {
        var swipes = 0
        while !element.waitForExistence(timeout: 3), swipes < 4 {
            app.swipeUp()
            swipes += 1
        }
        waitFor(element, description, file: file, line: line)
        if !element.isHittable { app.swipeUp() }
    }

    private func type(_ text: String, into field: String) {
        let textField = app.textFields[field]
        scrollTo(textField, "The \(field) field")
        textField.tap()
        textField.typeText(text)
    }

    private func openAddForm() {
        let add = app.navigationBars.buttons["Add Wine"]
        waitFor(add, "The Add Wine button")
        add.tap()
    }

    private func save() {
        app.navigationBars.buttons["Save"].tap()
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private func tapScrollingTo(_ button: XCUIElement, _ description: String) {
        scrollTo(button, description)
        button.tap()
    }

    // MARK: Tests

    func testAWineCanBeAddedDrunkRestoredEditedAndDeleted() {
        waitFor(app.staticTexts["Your Cellar Is Empty"], "The empty cellar message")

        // Add.
        openAddForm()
        type("Hillside Red", into: "Name")
        type("2018", into: "Vintage")
        save()

        let row = element(containing: "Hillside Red")
        waitFor(row, "The new wine's row")
        waitFor(element(containing: "1 wine"), "The wine and bottle count")

        // Drink the only bottle: the wine moves to Finished.
        row.tap()
        tapScrollingTo(app.buttons["Drank a Bottle"], "The Drank a Bottle button")
        waitFor(app.buttons["Move Back to Cellar"], "The restore button, once the wine is finished")

        goBack()
        waitFor(app.staticTexts["Nothing in the Cellar"], "The message for a cellar with only finished wines")
        app.segmentedControls.buttons["Finished"].tap()
        let finishedRow = element(containing: "Hillside Red")
        waitFor(finishedRow, "The wine in the Finished list")

        // Restore it.
        finishedRow.tap()
        tapScrollingTo(app.buttons["Move Back to Cellar"], "The restore button")
        waitFor(app.buttons["Move to Finished"], "The archive button, once the wine is back in the cellar")

        // Edit it.
        app.navigationBars.buttons["Edit"].tap()
        type("2019", into: "Drink From (Year)")
        save()
        scrollTo(element(containing: "From 2019"), "The drinking window set in the form")

        // Delete it.
        tapScrollingTo(app.buttons["Delete Wine"], "The Delete Wine button")
        let confirm = app.buttons["Delete"]
        waitFor(confirm, "The delete confirmation")
        confirm.tap()
        waitFor(app.staticTexts["Your Cellar Is Empty"], "The empty cellar message, after deleting")
    }

    func testAnImpossibleVintageIsRefusedAndNothingIsSaved() {
        openAddForm()
        type("Typo Wine", into: "Name")
        // The value that used to crash the app on save.
        type("20199", into: "Vintage")
        save()

        let alert = app.alerts["Check the Details"]
        waitFor(alert, "The validation alert")
        alert.buttons["OK"].tap()

        // The form is still open and asks before throwing the edit away.
        app.navigationBars.buttons["Cancel"].tap()
        let discard = app.buttons["Discard Changes"]
        waitFor(discard, "The discard confirmation")
        discard.tap()

        waitFor(app.staticTexts["Your Cellar Is Empty"], "The empty cellar message")
        XCTAssertFalse(element(containing: "Typo Wine").exists)
    }

    func testTheSommelierPointsToSettingsUntilAIIsSetUp() {
        app.tabBars.buttons["Sommelier"].tap()
        waitFor(app.staticTexts["Set Up the Sommelier"], "The sommelier's setup message")

        app.buttons["Open Settings"].tap()
        waitFor(app.navigationBars["Settings"], "The Settings screen")
        waitFor(app.switches["Sync with iCloud"], "The iCloud sync switch")
        waitFor(app.switches["Enable AI Features"], "The AI features switch")

        app.tabBars.buttons["Cellar"].tap()
        waitFor(app.staticTexts["Your Cellar Is Empty"], "The cellar tab")
    }
}
