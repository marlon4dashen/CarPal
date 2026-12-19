import XCTest

final class QuickAssessmentJourneyTests: XCTestCase {
    @MainActor
    func testQuickAssessmentJourneyThroughRegistrationResultsAndHistory() throws {
        continueAfterFailure = false

        let app = XCUIApplication()
        launch(app, scenario: "healthy")
        registerIfNeeded(app)

        openHistory(app)
        let historyRows = app.buttons.matching(identifier: "quickScan.historyRow")
        let initialCount = historyRows.count
        relaunch(app, scenario: "healthy")

        startScan(app)
        XCTAssertTrue(
            app.buttons["Cancel scan"].waitForExistence(timeout: 5),
            "Quick Scan displays a cancellable collection stage."
        )
        attach("01-quick-scan-progress")
        assertAssessment(app, status: "No issue detected")
        XCTAssertTrue(app.staticTexts["Warm idle"].exists)
        XCTAssertFalse(app.staticTexts["OUT OF 100"].exists)
        attach("02-quick-assessment-clean")
        let freezeFrameLimit = app.staticTexts["Freeze-frame data was unavailable."]
        reveal(freezeFrameLimit, in: app)
        XCTAssertTrue(freezeFrameLimit.exists)

        relaunch(app, scenario: "serviceSoon")
        startScan(app)
        assertAssessment(app, status: "Service soon")
        reveal(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "P0171")).firstMatch, in: app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "P0171")).firstMatch.exists)
        attach("03-quick-assessment-fault")

        relaunch(app, scenario: "serviceSoon")
        openHistory(app)
        XCTAssertEqual(historyRows.count, initialCount + 2)
        XCTAssertTrue(historyRows.firstMatch.isHittable)
        attach("04-quick-assessment-history")
        historyRows.firstMatch.tap()
        assertAssessment(app, status: "Service soon")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "P0171")).firstMatch.exists)

        relaunch(app, scenario: "incompleteData")
        startScan(app)
        assertAssessment(app, status: "Unable to assess")
        attach("05-quick-assessment-limited")

        relaunch(app, scenario: "moving")
        startScan(app)
        XCTAssertTrue(app.staticTexts["Vehicle is moving"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Quick Assessment"].exists)
        attach("06-quick-assessment-motion-block")

        relaunch(app, scenario: "healthy")
        startScan(app)
        tap(app.buttons["Cancel scan"], in: app)
        XCTAssertTrue(app.buttons["Keep assessment"].waitForExistence(timeout: 10),
                      "A result finishing during cancellation confirmation stays unsaved.")
        attach("07-quick-assessment-cancel-confirmation")
        tap(app.buttons["End scan"], in: app)
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 10))
        openHistory(app)
        XCTAssertEqual(historyRows.count, initialCount + 3, "Motion and cancellation save no rows.")
    }

    @MainActor
    private func registerIfNeeded(_ app: XCUIApplication) {
        let begin = app.buttons["Find adapter and read vehicle"]
        if !begin.exists, !begin.waitForExistence(timeout: 3) {
            XCTAssertTrue(app.navigationBars["Garage"].exists, app.debugDescription)
            return
        }

        begin.tap()
        pick("2020", from: "Select year", in: app)
        tap(app.buttons["Continue offline"], in: app)
        pick("NX 300", from: "Select model", in: app)
        pick("Signature", from: "Select trim", in: app)
        pick("Eminent White Pearl", from: "Not set", in: app)
        tap(app.buttons["Confirm and save vehicle"], in: app)
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func startScan(_ app: XCUIApplication) {
        let check = app.buttons["Check"]
        if check.exists {
            tap(check, in: app)
            XCTAssertTrue(app.staticTexts["Adapter connected"].waitForExistence(timeout: 15))
        }

        tap(app.buttons["quickScan.open"], in: app)
        XCTAssertTrue(app.staticTexts["Park before scanning"].waitForExistence(timeout: 5))
        tap(app.buttons["quickScan.confirmStart"], in: app)
    }

    @MainActor
    private func assertAssessment(_ app: XCUIApplication, status: String) {
        XCTAssertTrue(app.navigationBars["Quick Assessment"].waitForExistence(timeout: 30))
        let statusLabel = app.staticTexts["quickAssessment.status"]
        XCTAssertTrue(statusLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(statusLabel.label, status)
    }

    @MainActor
    private func openHistory(_ app: XCUIApplication) {
        tap(app.buttons["View scan history"], in: app)
        XCTAssertTrue(app.navigationBars["Scan History"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func launch(_ app: XCUIApplication, scenario: String) {
        app.launchArguments = ["-useMockAdapter", "-mockScanScenario", scenario]
        app.launch()
    }

    @MainActor
    private func relaunch(_ app: XCUIApplication, scenario: String) {
        app.terminate()
        launch(app, scenario: scenario)
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func pick(_ option: String, from title: String, in app: XCUIApplication) {
        let picker = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        tap(picker, in: app)
        let choice = app.buttons.matching(identifier: option).firstMatch
        if choice.exists || choice.waitForExistence(timeout: 2) {
            tap(choice, in: app)
        } else {
            tap(app.descendants(matching: .any).matching(identifier: option).firstMatch, in: app)
        }
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 {
            if element.isHittable { return }
            app.swipeUp()
        }
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        if !(element.exists || element.waitForExistence(timeout: 2)) || !element.isHittable {
            reveal(element, in: app)
        }
        XCTAssertTrue(element.isHittable, "Could not tap \(element) in \(app.debugDescription)")
        element.tap()
    }

    @MainActor
    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
