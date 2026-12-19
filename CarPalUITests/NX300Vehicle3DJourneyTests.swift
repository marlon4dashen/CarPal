import UIKit
import XCTest

final class NX300Vehicle3DJourneyTests: XCTestCase {
    @MainActor
    func testWarmUpSnapshot() {
        continueAfterFailure = false
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "warmUp")
        scan(app, expecting: "Partial scan", returnToGarage: false)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "No confirmed fault codes")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "52")).firstMatch.exists)
        attach("warm-up-snapshot")
        tap(app.buttons["Export Quick Scan diagnostics"], in: app)
        let filename = app.textFields["DOCPicker.filenameTextField"]
        XCTAssertTrue(filename.waitForExistence(timeout: 10))
        XCTAssertEqual(filename.value as? String, "CarPal-quick-scan")
        attach("quick-scan-export")
        app.buttons["Save"].tap()
        if app.buttons["Keep Both"].waitForExistence(timeout: 2) { app.buttons["Keep Both"].tap() }
        XCTAssertTrue(filename.waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.alerts["Unable to export diagnostics"].exists)
        XCTAssertTrue(app.navigationBars["Quick Assessment"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testTripReport() {
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "healthy", trip: true)
        tap(app.buttons["trips.open"], in: app)
        let row = app.buttons.matching(identifier: "trip.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        attach("trip-history")
        row.tap()
        XCTAssertTrue(app.navigationBars["Trip Health Report"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Trip route"].waitForExistence(timeout: 5))
        attach("trip-report")
        let map = app.descendants(matching: .any)["trip.routeMap"]
        XCTAssertTrue(map.waitForExistence(timeout: 5))
        let start = map.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: map.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)))
        let fit = app.buttons["Fit route"]
        XCTAssertTrue(fit.waitForExistence(timeout: 5))
        attach("trip-pan")
        fit.tap()
        XCTAssertTrue(fit.waitForNonExistence(timeout: 4))
        // Scroll outside the map, which owns camera gestures.
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.85))
        let up = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.35))
        edge.press(forDuration: 0.1, thenDragTo: up)
        XCTAssertTrue(app.staticTexts["Detected events"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Sensor details"].waitForExistence(timeout: 4))
        attach("trip-systems")
        if !app.buttons["trip.Engine"].isHittable { up.press(forDuration: 0.1, thenDragTo: edge) }
        tap(app.buttons["trip.Engine"], in: app)
        XCTAssertTrue(app.descendants(matching: .any)["trip.model"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Engine · Warning"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.activityIndicators.firstMatch.waitForNonExistence(timeout: 10))
        attach("trip-inspection")
        app.terminate()
        _ = launchGarage(app, scenario: "healthy")
        tap(app.buttons["trips.open"], in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        XCTAssertTrue(app.navigationBars["Trip Health Report"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSavedWarningAndReplacementScan() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let scene = launchGarage(app, scenario: "serviceSoon")
        attach("01-garage")
        XCTAssertTrue(app.buttons["Settings"].exists)
        if app.buttons["Check"].exists {
            XCTAssertFalse(app.buttons["quickScan.open"].exists)
            app.buttons["Advanced Tools"].tap()
            let troubleCodes = button("Trouble Codes", in: app)
            XCTAssertTrue(troubleCodes.waitForExistence(timeout: 4))
            XCTAssertFalse(troubleCodes.isEnabled)
            attach("02-tools-offline")
            app.buttons["Done"].tap()
        }

        scan(app, expecting: "Service soon")
        app.buttons["Interactive"].tap()
        attach("03-engine-warning")
        scene.coordinate(withNormalizedOffset: CGVector(dx: 0.26, dy: 0.50)).tap()
        let confirmed = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "P0171")).firstMatch
        XCTAssertTrue(confirmed.waitForExistence(timeout: 4), "Tap the visible 3D marker to inspect its finding")
        attach("04-engine-detail")
        XCTAssertTrue(app.staticTexts["Book a diagnostic inspection"].exists)
        app.buttons["Done"].tap()
        openSystem("Engine", in: app)
        XCTAssertTrue(confirmed.waitForExistence(timeout: 4))
        app.buttons["Done"].tap()
        app.buttons["Advanced Tools"].tap()
        for tool in ["Trouble Codes", "Freeze Frame", "Emissions Readiness", "Live Data", "ECU Self-Tests"] {
            let entry = button(tool, in: app)
            XCTAssertTrue(entry.waitForExistence(timeout: 4))
            XCTAssertTrue(entry.isEnabled)
        }
        attach("05-tools-ready")
        button("Trouble Codes", in: app).tap()
        XCTAssertTrue(app.navigationBars["Trouble Codes"].waitForExistence(timeout: 8))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 5))

        app.terminate()
        _ = launchGarage(app, scenario: "healthy")
        XCTAssertTrue(app.staticTexts["Service soon"].exists)
        scan(app, expecting: "No issue detected")
        attach("06-healthy")
        XCTAssertTrue(app.staticTexts["No issue detected"].exists)
        tap(app.buttons["View scan history"], in: app)
        XCTAssertTrue(app.navigationBars["Scan History"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDefaultNX300LoadsAndRotates() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let scene = launchGarage(app, scenario: "healthy")
        attach("07-default")
        let start = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.50))
        let end = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.50))
        start.press(forDuration: 0.1, thenDragTo: end)
        attach("08-horizontal")
        let down = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.84))
        end.press(forDuration: 0.1, thenDragTo: down)
        attach("09-vertical")
        scene.pinch(withScale: 1.25, velocity: 1)
        attach("10-zoom")
        app.buttons["Interactive"].tap()
        app.buttons["Reset view"].tap()
        attach("11-reset")
        app.buttons["Open hood"].tap()
        XCTAssertTrue(app.buttons["Close hood"].waitForExistence(timeout: 5))
        attach("12-hood")
        app.buttons["Close hood"].tap()
        openSystem("Tires", in: app)
        button("Front left", in: app).tap()
        let pressure = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'pressure' OR label CONTAINS 'TPMS'")).firstMatch
        XCTAssertTrue(pressure.waitForExistence(timeout: 4))
        XCTAssertFalse(app.navigationBars["Quick Assessment"].exists)
        attach("13-tire-availability")
    }

    @MainActor
    private func launchGarage(_ app: XCUIApplication, scenario: String, trip: Bool = false) -> XCUIElement {
        app.launchArguments = ["-useMockAdapter", "-mockScanScenario", scenario] + (trip ? ["-simulateTrip"] : [])
        app.launch()
        registerIfNeeded(app)
        let scene = app.descendants(matching: .any).matching(identifier: "vehicle.3dScene").firstMatch
        XCTAssertTrue(scene.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["Interactive"])
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 12), .completed)
        XCTAssertTrue(app.staticTexts["Loading vehicle model"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["3D model unavailable"].exists)
        return scene
    }

    @MainActor
    private func scan(_ app: XCUIApplication, expecting status: String, returnToGarage: Bool = true) {
        if app.buttons["Check"].exists { app.buttons["Check"].tap() }
        let scan = app.buttons["quickScan.open"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: scan)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed)
        tap(scan, in: app)
        tap(app.buttons["quickScan.confirmStart"], in: app)
        let result = app.staticTexts["quickAssessment.status"]
        XCTAssertTrue(result.waitForExistence(timeout: 30))
        XCTAssertEqual(result.label, status)
        guard returnToGarage else { return }
        app.navigationBars["Quick Assessment"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func openSystem(_ name: String, in app: XCUIApplication) {
        app.buttons["Systems"].tap()
        let item = button(name, in: app)
        XCTAssertTrue(item.waitForExistence(timeout: 4))
        item.tap()
    }

    @MainActor
    private func button(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    @MainActor
    func testThemeSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "lowTirePressure")
        app.buttons["Settings"].tap()
        app.buttons["Light"].tap()
        attach("theme-settings")
        app.buttons["Done"].tap()
        app.buttons["Interactive"].tap()
        attach("theme-light")
        app.terminate()
        _ = launchGarage(app, scenario: "lowTirePressure")
        app.buttons["Advanced Tools"].tap()
        attach("light-tools")
        app.buttons["Done"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Light"].isSelected)
        app.buttons["Dark"].tap()
        app.buttons["Done"].tap()
        app.buttons["Interactive"].tap()
        attach("theme-dark")
    }

    @MainActor
    func testTireDemo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let scene = launchGarage(app, scenario: "lowTirePressure")
        let wheel = scene.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.75))
        XCTAssertFalse(app.buttons["Systems"].exists)
        attach("view-only")
        wheel.tap()
        XCTAssertFalse(app.navigationBars["Tires"].exists)
        app.buttons["Interactive"].tap()
        attach("14-tire-highlight")
        wheel.tap()
        XCTAssertTrue(app.staticTexts["Front left tire"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Low pressure"].exists)
        attach("15-tire-readings")
        for position in ["Front right", "Rear left", "Rear right"] {
            button(position, in: app).tap()
            XCTAssertTrue(app.staticTexts[position + " tire"].exists)
            XCTAssertFalse(app.staticTexts["Low pressure"].exists)
        }
        app.buttons["Done"].tap()
        app.buttons["Interactive"].tap()
        XCTAssertFalse(app.buttons["Reset view"].exists)
        if app.buttons["Check"].exists { app.buttons["Check"].tap() }
        let scan = app.buttons["quickScan.open"]
        XCTAssertTrue(scan.wait(for: \.isEnabled, toEqual: true, timeout: 15))
        tap(scan, in: app)
        tap(app.buttons["quickScan.confirmStart"], in: app)
        XCTAssertTrue(app.staticTexts["TPMS demo · Simulated readings"].waitForExistence(timeout: 30))
        attach("tpms-quick-scan")
        app.terminate()
        _ = launchGarage(app, scenario: "healthy")
        app.buttons["Interactive"].tap()
        openSystem("Tires", in: app)
        button("Front left", in: app).tap()
        XCTAssertTrue(app.staticTexts["TPMS unavailable"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["Low pressure"].exists)
    }

    @MainActor
    private func registerIfNeeded(_ app: XCUIApplication) {
        let begin = app.buttons["Find adapter and read vehicle"]
        if !begin.exists && !begin.waitForExistence(timeout: 3) {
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
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        if !(element.exists || element.waitForExistence(timeout: 2)) || !element.isHittable {
            for _ in 0..<10 where !element.isHittable {
                app.swipeUp()
            }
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
