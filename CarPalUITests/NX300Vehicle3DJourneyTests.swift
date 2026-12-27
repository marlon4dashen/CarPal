import UIKit
import XCTest

final class NX300Vehicle3DJourneyTests: XCTestCase {
    @MainActor
    func testMonitoringCheckpoints() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (preview, step, title) in [("setup", "Setup", "Setup required"),
                                       ("phone", "Partial", "Phone monitoring ready"),
                                       ("full", "Full", "Full monitoring ready")] {
            _ = launchGarage(app, scenario: "healthy", preview: preview)
            let checkpoint = app.buttons["monitor." + step]
            XCTAssertTrue(checkpoint.isSelected)
            let bottom = step == "Full" ? checkpoint : app.buttons["monitor.settings"]
            let gap = app.frame.maxY - bottom.frame.maxY
            XCTAssertLessThan(gap, 120, "Readiness should sit near the bottom safe area")
            XCTAssertEqual(app.buttons["monitor.settings"].exists, step != "Full")
            attach("stage-" + preview)
            tap(checkpoint, in: app)
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 4))
            attach("tip-" + preview)
            app.terminate()
        }
    }

    @MainActor
    func testAdapterSettingsShortcut() {
        continueAfterFailure = false
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "healthy", preview: "phone")
        tap(app.buttons["monitor.settings"], in: app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let connect = app.buttons["adapter.connect"]
        XCTAssertTrue(connect.waitForExistence(timeout: 4))
        attach("adapter-settings")
        tap(connect, in: app)
        XCTAssertTrue(connect.waitForNonExistence(timeout: 6))
    }

    @MainActor
    func testDriveSetupAndMonitoring() {
        continueAfterFailure = false
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "healthy")
        app.terminate()
        _ = launchGarage(app, scenario: "healthy")
        XCTAssertFalse(app.buttons["monitor.enter"].exists)
        attach("monitor-garage")
        tap(app.buttons["monitor.open"], in: app)
        XCTAssertTrue(app.navigationBars["Monitoring status"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["monitor.enter"].exists)
        attach("monitor-status")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["monitor.open"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDrivingInsights() {
        continueAfterFailure = false
        for full in [true, false] {
            let app = XCUIApplication()
            app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory",
                                   "-appearance.theme", full ? "dark" : "light"]
            if full { app.launchArguments += ["-simulateInsights", "-simulateHabits"] }
            app.launch()
            registerIfNeeded(app)
            app.buttons["garage.actions"].tap()
            app.buttons["Trip History"].tap()
            let entry = app.buttons["trip.insights"]
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            attach(full ? "weekly-history" : "empty-history")
            entry.tap()
            let text = full ? "Drives under 10 minutes" : "No driver trips in the previous 30 days"
            XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 8))
            attach(full ? "weekly" : "weekly-empty")
            if full {
                XCTAssertTrue(app.staticTexts["This period · 4 of 8"].exists)
                app.swipeUp()
                let details = app.buttons["Warning details"]
                XCTAssertTrue(details.waitForExistence(timeout: 4))
                details.tap()
                app.swipeUp()
                XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'P0420'")).firstMatch.exists)
                attach("weekly-warning")
            }
            app.navigationBars.buttons.firstMatch.tap()
            let mode = app.buttons["trip.travelMode"].firstMatch
            XCTAssertTrue(mode.waitForExistence(timeout: 4))
            mode.tap()
            attach(full ? "role-menu" : "light-role-menu")
            app.buttons["Driver"].tap()
            XCTAssertTrue(app.buttons["Driver"].waitForNonExistence(timeout: 4))
            app.buttons["trip.latest"].tap()
            XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
            attach(full ? "weekly-trip" : "empty-trip")
            if full { XCTAssertTrue(app.buttons["trip.focusEvent"].firstMatch.waitForExistence(timeout: 4)) }
            attach(full ? "role-driver" : "light-role-driver")
            if full {
                let chip = app.buttons.matching(identifier: "trip.focusEvent").firstMatch
                if !chip.isHittable {
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.45)), withVelocity: .slow, thenHoldForDuration: 0.2)
                }
                chip.tap()
                XCTAssertTrue(app.buttons["Fit route"].waitForExistence(timeout: 4))
                attach("focus")
                app.buttons["Fit route"].tap()
                XCTAssertTrue(app.buttons["Fit route"].waitForNonExistence(timeout: 4))
                attach("restored")
                app.navigationBars.buttons.firstMatch.tap()
                entry.tap()
                XCTAssertTrue(app.staticTexts["Total events"].waitForExistence(timeout: 6))
                XCTAssertTrue(app.staticTexts["2"].exists)
                attach("weekly-tagged")
            }
            app.terminate()
        }
    }

    @MainActor
    func testFuel() { verifyFuel(partial: false) }

    @MainActor
    func testPartialFuel() { verifyFuel(partial: true) }

    @MainActor
    private func verifyFuel(partial: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-simulateFuel",
                               "-appearance.theme", partial ? "light" : "dark"]
        if partial { app.launchArguments.append("-fuelGap") }
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        let insights = app.buttons["trip.insights"]
        XCTAssertTrue(insights.waitForExistence(timeout: 6))
        insights.tap()
        let price = app.buttons["fuel.price"]
        XCTAssertTrue(price.waitForExistence(timeout: 6))
        attach("fuel-week")
        price.tap()
        XCTAssertTrue(app.buttons["My price"].waitForExistence(timeout: 5))
        _ = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Survey ")).firstMatch.waitForExistence(timeout: 10)
        attach("regional")
        app.buttons["My price"].tap()
        let field = app.textFields["fuel.amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        attach("price-sheet")
        field.tap()
        field.typeText("1.659")
        app.buttons["Save"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts[partial ? "Est. partial cost" : "Est. cost"].waitForExistence(timeout: 4))
        attach("fuel-cost")
        price.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        attach("price-edited")
        app.buttons["Cancel"].tap()
        button("Fuel details", in: app).tap()
        attach("week-details")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["trip.latest"].tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        app.buttons["report.Efficiency"].tap()
        attach("fuel-trip")
        XCTAssertTrue(app.buttons["About this estimate"].firstMatch.waitForExistence(timeout: 5))
        attach("fuel-details")
        price.tap()
        let regional = app.buttons["Regional average"]
        XCTAssertTrue(regional.waitForExistence(timeout: 5))
        regional.tap()
        app.buttons["Save"].tap()
        XCTAssertTrue(regional.waitForNonExistence(timeout: 5))
        let quote = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Survey ' OR label CONTAINS 'Regional price unavailable'")).firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout: 20))
        attach("automatic-price")
    }

    @MainActor
    func testCompareDrives() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-simulateBaseline"]
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        let latest = app.buttons["trip.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: 8))
        latest.tap()
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.86))
        let up = app.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.34))
        app.buttons["report.Health"].tap()
        let sensors = button("Sensor details", in: app)
        for _ in 0..<6 {
            if sensors.isHittable { break }
            edge.press(forDuration: 0.1, thenDragTo: up, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        sensors.tap()
        let compare = button("Compare drives", in: app)
        XCTAssertTrue(compare.waitForExistence(timeout: 6))
        func frameCard() {
            for _ in 0..<5 {
                let delta = compare.frame.minY - app.frame.height * 0.20
                if delta < 26 { break }
                let destination = edge.withOffset(CGVector(dx: 0, dy: -min(delta, app.frame.height * 0.57)))
                edge.press(forDuration: 0.1, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.3)
            }
        }
        frameCard()
        attach("baseline-closed")
        compare.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Running voltage")).firstMatch.waitForExistence(timeout: 5))
        frameCard()
        attach("baseline-open")
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        picker.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(picker.buttons.element(boundBy: 0).isSelected)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "7 days")).firstMatch.waitForExistence(timeout: 5))
        attach("baseline-week")
        edge.press(forDuration: 0.1, thenDragTo: up)
        attach("baseline-details")
    }

    @MainActor
    func testTripReport() {
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: "healthy", trip: true)
        XCTAssertFalse(app.buttons["quickScan.open"].exists)
        XCTAssertFalse(app.buttons["View scan history"].exists)
        XCTAssertFalse(app.buttons["trip.latest"].exists)
        attach("garage")
        app.buttons["garage.actions"].tap()
        XCTAssertTrue(app.buttons["Advanced Tools"].waitForExistence(timeout: 4))
        attach("garage-actions")
        app.buttons["Trip History"].tap()
        let row = app.buttons["trip.latest"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        attach("trip-history")
        row.tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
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
        app.buttons["report.Efficiency"].tap()
        attach("efficiency-empty")
        app.buttons["report.Health"].tap()
        attach("health")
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
        _ = launchGarage(app, scenario: "healthy", trip: true)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons.matching(identifier: "trip.latest").count, 1)
        let older = app.buttons.matching(identifier: "trip.row").firstMatch
        XCTAssertTrue(older.waitForExistence(timeout: 5))
        older.tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Trip History"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["garage.actions"].waitForExistence(timeout: 5))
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
    private func launchGarage(_ app: XCUIApplication, scenario: String, trip: Bool = false, preview: String? = nil) -> XCUIElement {
        app.launchArguments = ["-useMockAdapter", "-mockScanScenario", scenario] + (trip ? ["-simulateTrip"] : [])
        if let preview { app.launchArguments += ["-mockReadiness", preview] }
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
        XCTAssertTrue(app.switches["Automatic trips"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["Detect trips with iPhone"].exists)
        app.buttons["Light"].tap()
        attach("theme-settings")
        app.buttons["Done"].tap()
        app.buttons["Interactive"].tap()
        attach("theme-light")
        app.terminate()
        _ = launchGarage(app, scenario: "lowTirePressure")
        app.buttons["garage.actions"].tap()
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
        let enter = app.buttons["monitor.enter"]
        XCTAssertTrue(enter.waitForExistence(timeout: 12))
        attach("drive-onboarding")
        enter.tap()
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

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testVehicleCapabilityScan() { verifyCapabilities(moving: false) }

    @MainActor
    func testCapabilityMoving() { verifyCapabilities(moving: true) }

    @MainActor
    private func verifyCapabilities(moving: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        _ = launchGarage(app, scenario: moving ? "moving" : "healthy")
        app.buttons["Settings"].tap()
        let connect = app.buttons["adapter.connect"]
        if connect.waitForExistence(timeout: 3) {
            tap(connect, in: app)
            XCTAssertTrue(connect.waitForNonExistence(timeout: 6))
        }
        app.buttons["Done"].tap()
        app.buttons["garage.actions"].tap()
        app.buttons["Advanced Tools"].tap()
        let tool = button("Vehicle Capability Scan", in: app)
        XCTAssertTrue(tool.waitForExistence(timeout: 5))
        XCTAssertTrue(tool.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        attach("capability-tools")
        tool.tap()
        let start = app.buttons["capability.start"]
        let stop = app.buttons["capability.stop"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        attach("capability-ready")
        tap(start, in: app)
        if moving {
            XCTAssertTrue(app.staticTexts["Scan stopped. Park before trying again."].waitForExistence(timeout: 6))
            XCTAssertFalse(app.buttons["capability.export"].exists)
            attach("capability-moving")
            return
        }
        XCTAssertTrue(stop.waitForExistence(timeout: 3))
        attach("capability-progress")
        tap(stop, in: app)
        XCTAssertTrue(app.staticTexts["Scan stopped"].waitForExistence(timeout: 6))
        attach("capability-stopped")
        tap(start, in: app)
        XCTAssertTrue(app.staticTexts["Scan complete"].waitForExistence(timeout: 20))
        attach("capability-complete")
        tap(app.buttons["capability.list"], in: app)
        app.swipeUp()
        attach("capability-expanded")
        app.swipeDown()
        tap(app.buttons["capability.list"], in: app)
        let export = app.buttons["capability.export"]
        XCTAssertTrue(export.waitForExistence(timeout: 4))
        XCTAssertTrue(export.label.contains("Export scan"))
        tap(export, in: app)
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 6)
                      || app.buttons["Copy"].exists || app.buttons["Save to Files"].exists)
        attach("capability-export")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testHistoricalHabits() {
        continueAfterFailure = false
        for sparse in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-legacyHabits",
                                   sparse ? "-sparseHabits" : "-simulateHabits", "-appearance.theme", sparse ? "light" : "dark"]
            app.launch()
            registerIfNeeded(app)
            app.buttons["garage.actions"].tap()
            app.buttons["Trip History"].tap()
            let latest = app.buttons["trip.latest"]
            XCTAssertTrue(latest.waitForExistence(timeout: 8))
            latest.tap()
            XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
            if !sparse {
                XCTAssertTrue(app.buttons["trip.focusEvent"].firstMatch.waitForExistence(timeout: 5))
                attach("legacy-habits-map")
            }
            let evidence = app.descendants(matching: .any)[sparse ? "habits.unavailable" : "habits.replay"]
            for _ in 0..<4 {
                if evidence.isHittable && evidence.frame.maxY < app.frame.height * 0.82 { break }
                let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.78))
                edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.39)),
                           withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(evidence.isHittable)
            attach(sparse ? "legacy-habits-unavailable" : "legacy-habits-coverage")
            if !sparse {
                app.navigationBars.buttons.firstMatch.tap()
                app.buttons["trip.insights"].tap()
                let weekly = app.descendants(matching: .any)["habits.weekReplay"]
                XCTAssertTrue(weekly.waitForExistence(timeout: 8))
                if !weekly.isHittable { app.swipeUp() }
                XCTAssertTrue(weekly.isHittable)
                attach("legacy-habits-week")
            }
            app.terminate()
        }
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testLongStopTooltip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-legacyHabits", "-simulateStop"]
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        let latest = app.buttons["trip.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: 10))
        latest.tap()
        let toggle = app.switches["habits.preview"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        let chip = app.buttons.matching(identifier: "trip.focusEvent").firstMatch
        XCTAssertFalse(chip.exists)
        let control = toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5))
        control.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        let noGPS = app.buttons["trip.unmappedEvent"].firstMatch
        XCTAssertTrue(noGPS.waitForExistence(timeout: 4))
        attach("stop-pin")
        noGPS.tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].label.contains("15"))
        attach("no-gps")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.2)).tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForNonExistence(timeout: 4))
        let dot = app.buttons["trip.eventDot"].firstMatch
        XCTAssertTrue(dot.waitForExistence(timeout: 4))
        dot.tap()
        let pin = app.buttons["trip.eventPin"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 5))
        attach("stop-focus")
        pin.tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].label.contains("25"))
        attach("stop-tooltip")
    }

    @MainActor
    func testEventPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-legacyHabits"]
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        let latest = app.buttons["trip.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: 10))
        latest.tap()
        let toggle = app.switches["habits.preview"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        let chip = app.buttons.matching(identifier: "trip.focusEvent").firstMatch
        XCTAssertFalse(chip.exists)
        attach("preview-off")
        let control = toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5))
        control.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        attach("preview-on")
        let dot = app.buttons["trip.eventDot"].firstMatch
        XCTAssertTrue(dot.waitForExistence(timeout: 4))
        dot.tap()
        let pin = app.buttons["trip.eventPin"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 5))
        pin.tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForExistence(timeout: 5))
        attach("event-tooltip")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.2)).tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForNonExistence(timeout: 4))
        control.tap()
        XCTAssertTrue(chip.waitForNonExistence(timeout: 4))
        control.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        app.navigationBars["Trip report"].buttons.firstMatch.tap()
        app.buttons["trip.travelMode"].firstMatch.tap()
        app.buttons["Passenger"].tap()
        latest.tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
        app.navigationBars["Trip report"].buttons.firstMatch.tap()
        app.buttons["trip.travelMode"].firstMatch.tap()
        app.buttons["Driver"].tap()
        latest.tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        XCTAssertFalse(chip.exists)
        control.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.8)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.3)), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(app.staticTexts["Preview counts"].exists)
        attach("preview-counts")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'using saved speeds'")).firstMatch.exists)
        app.buttons["habits.replay"].tap()
        XCTAssertTrue(app.staticTexts["How events are counted"].waitForExistence(timeout: 4))
        attach("counts-help")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.15)).tap()
        app.buttons["Preview times"].firstMatch.tap()
        let row = app.buttons["trip.eventRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4))
        row.tap()
        XCTAssertTrue(app.staticTexts["trip.eventDetail"].waitForExistence(timeout: 5))
        attach("row-tooltip")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testReportHelp() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-legacyHabits",
                               "-simulateFuel", "-fuelGap", "-appearance.theme", "light"]
        app.launch()
        registerIfNeeded(app)
        func help(_ title: String, _ name: String) {
            let control = app.buttons[title].firstMatch
            XCTAssertTrue(control.waitForExistence(timeout: 6))
            if !control.isHittable { app.swipeUp() }
            control.tap()
            XCTAssertTrue(app.staticTexts[title].firstMatch.waitForExistence(timeout: 4))
            attach(name)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.12)).tap()
            XCTAssertTrue(app.staticTexts[title].firstMatch.waitForNonExistence(timeout: 4))
        }
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        app.buttons["trip.insights"].tap()
        help("About weekly counts", "weekly-help")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["trip.latest"].tap()
        help("About the route", "route-help")
        app.buttons["report.Efficiency"].tap()
        attach("fuel")
        help("About this estimate", "fuel-help")
        help("What’s in the export", "export-help")
        app.buttons["report.Health"].tap()
        attach("health-light")
        help("About this check", "health-help")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    private func openFuelReport(_ app: XCUIApplication, latest: Bool = true) {
        let row = app.buttons[latest ? "trip.latest" : "trip.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 6))
        tap(row, in: app)
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        app.buttons["report.Efficiency"].tap()
        XCTAssertTrue(app.staticTexts["Ownership efficiency"].waitForExistence(timeout: 6))
    }

    @MainActor
    private func fuelFixture(_ flags: [String], light: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory",
                               "-appearance.theme", light ? "light" : "dark"] + flags
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        openFuelReport(app)
        return app
    }

    @MainActor
    private func fuelText(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    private func tapFuelControl(_ control: XCUIElement, in app: XCUIApplication) {
        let tab = app.buttons["report.Efficiency"]
        XCTAssertTrue(control.waitForExistence(timeout: 4))
        for _ in 0..<6 {
            let top = app.navigationBars["Trip report"].frame.maxY
            let bottom = tab.frame.minY
            let midpoint = control.frame.midY
            // XCUITest can report a report-row button hittable under the pinned tab bar.
            if midpoint > top + 12 && midpoint < bottom - 12 && control.isHittable {
                control.tap()
                return
            }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: midpoint >= bottom - 12 ? 0.73 : 0.35))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: midpoint >= bottom - 12 ? 0.35 : 0.73))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        XCTFail("Could not bring fuel control above the report tab bar: \(control.debugDescription)")
    }

    @MainActor
    private func fuelHelp(_ title: String, capture: String, in app: XCUIApplication) {
        let control = app.buttons[title].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        // Converting accessibility coordinates can return 43.99999999999994 for a 44 pt frame.
        let minimum: CGFloat = 44 - 1e-9
        XCTAssertGreaterThanOrEqual(control.frame.width, minimum)
        XCTAssertGreaterThanOrEqual(control.frame.height, minimum)
        tapFuelControl(control, in: app)
        let heading = app.staticTexts[title].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        attach(capture)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.12)).tap()
        XCTAssertTrue(heading.waitForNonExistence(timeout: 4))
        attach(capture + "-dismissed")
    }

    @MainActor
    func testFuelEvidenceProvisional() { verifyFuelEvidenceProvisional(light: false) }

    @MainActor
    func testFuelEvidenceProvisionalAlternateTheme() { verifyFuelEvidenceProvisional(light: true) }

    @MainActor
    private func verifyFuelEvidenceProvisional(light: Bool) {
        let app = fuelFixture(["-simulate019D", "-fuelPriced"], light: light)
        attach("A01-provisional")
        for label in ["2.04 L", "3.47", "provisional"] {
            XCTAssertTrue(fuelText(label, in: app).exists, label)
        }
        fuelHelp("About this estimate", capture: "A07-estimate", in: app)
        XCTAssertTrue(fuelText("8.5 L/100 km", in: app).waitForExistence(timeout: 4))
        attach("A07-details")
        app.swipeUp()
        attach("A07-details-scrolled")
        app.swipeUp()
        attach("A01-readings")
        fuelHelp("About fuel readings", capture: "A07-readings", in: app)
    }

    @MainActor
    func testFuelEvidenceExportOnly() { verifyFuelEvidenceExport(light: false) }

    @MainActor
    func testFuelEvidenceExportOnlyAlternateTheme() { verifyFuelEvidenceExport(light: true) }

    @MainActor
    private func verifyFuelEvidenceExport(light: Bool) {
        let app = fuelFixture(["-simulate019D", "-fuelPriced"], light: light)
        app.swipeUp()
        verifyFuelExport(in: app)
    }

    @MainActor
    private func verifyFuelExport(in app: XCUIApplication) {
        let export = app.buttons["fuel.export"].firstMatch
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        let filename = app.textFields["DOCPicker.filenameTextField"]
        let save = app.buttons["Save"].firstMatch
        attach("A08-before")
        tapFuelControl(export, in: app)
        XCTAssertTrue(save.waitForExistence(timeout: 25), app.debugDescription)
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        attach("A08-files")

        // Files opens inside a presentation sheet on iOS 26. The accessibility
        // Cancel proxy overlays the More menu, so use the visible sheet gesture.
        let top = app.coordinate(withNormalizedOffset: .zero)
        let from = top.withOffset(CGVector(dx: picker.frame.midX, dy: picker.frame.minY - 9))
        let to = top.withOffset(CGVector(dx: picker.frame.midX, dy: app.frame.height * 0.85))
        from.press(forDuration: 0.05, thenDragTo: to)
        if !picker.waitForNonExistence(timeout: 6), app.buttons["Browse"].exists {
            app.buttons["Browse"].tap()
            let cancel = app.buttons["Cancel"].firstMatch
            if cancel.waitForExistence(timeout: 5) { cancel.tap() }
        }
        XCTAssertTrue(picker.waitForNonExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(filename.waitForNonExistence(timeout: 5))
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        XCTAssertTrue(export.isHittable)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        attach("A08-cancel")
        #if targetEnvironment(simulator)
        // Save only in the simulator's local Files area. Never replace a prior export.
        tapFuelControl(export, in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 25))
        let localRoot = app.otherElements.matching(NSPredicate(format: "identifier CONTAINS %@", "com.apple.FileProvider.LocalStorage")).firstMatch
        if !localRoot.exists {
            if app.buttons["Browse"].exists { app.buttons["Browse"].tap() }
            let local = app.staticTexts["On My iPhone"].firstMatch
            XCTAssertTrue(local.waitForExistence(timeout: 10), app.debugDescription)
            local.tap()
        }
        XCTAssertTrue(localRoot.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        attach("A08-local")
        save.tap()
        if app.buttons["Keep Both"].waitForExistence(timeout: 3) { app.buttons["Keep Both"].tap() }
        XCTAssertTrue(picker.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(filename.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        attach("A08-saved")
        #endif
    }

    @MainActor
    func testFuelEvidenceContext() { verifyFuelEvidenceContext(light: true) }

    @MainActor
    func testFuelEvidenceContextAlternateTheme() { verifyFuelEvidenceContext(light: false) }

    @MainActor
    private func verifyFuelEvidenceContext(light: Bool) {
        let app = fuelFixture(["-simulate019D", "-fuelUnavailable"], light: light)
        attach("A02-context")
        XCTAssertTrue(fuelText("35.7", in: app).exists)
        XCTAssertTrue(fuelText("Gasoline", in: app).exists)
        XCTAssertFalse(app.buttons["fuel.price"].exists)
        XCTAssertFalse(fuelText("Fuel used", in: app).exists)
        XCTAssertFalse(fuelText("Est. cost", in: app).exists)
        app.swipeUp()
        attach("A02-readings")
        fuelHelp("About fuel readings", capture: "A02-help", in: app)
        XCTAssertTrue(fuelText("35.7", in: app).exists)
    }

    @MainActor
    func testFuelEvidenceDirect() { verifyFuelEvidenceDirect(light: true) }

    @MainActor
    func testFuelEvidenceDirectAlternateTheme() { verifyFuelEvidenceDirect(light: false) }

    @MainActor
    private func verifyFuelEvidenceDirect(light: Bool) {
        let app = fuelFixture(["-simulate019D", "-fuelDirect", "-fuelPriced"], light: light)
        attach("A03-direct")
        XCTAssertTrue(fuelText("2.04 L", in: app).exists)
        XCTAssertFalse(fuelText("provisional", in: app).exists)
        XCTAssertTrue(fuelText("8.5 L/100 km", in: app).waitForExistence(timeout: 4))
        attach("A03-details")
        app.swipeUp()
        attach("A03-details-scrolled")
    }

    @MainActor
    func testFuelEvidencePartial() { verifyFuelEvidencePartial(light: true) }

    @MainActor
    func testFuelEvidencePartialAlternateTheme() { verifyFuelEvidencePartial(light: false) }

    @MainActor
    private func verifyFuelEvidencePartial(light: Bool) {
        let app = fuelFixture(["-simulate019D", "-fuelGap", "-fuelPriced"], light: light)
        attach("A04-partial")
        for label in ["1.02 L", "1.73", "partial", "provisional"] {
            XCTAssertTrue(fuelText(label, in: app).exists, label)
        }
        fuelHelp("About this estimate", capture: "A04-help", in: app)
        XCTAssertTrue(fuelText("1.02 L", in: app).exists)
        app.swipeUp()
        attach("A04-readings")
    }

    @MainActor
    private func enterFuelPrice(_ amount: String, in input: XCUIElement) {
        // Check each decimal-pad keystroke before sending the next one.
        var expected = ""
        for character in amount {
            input.typeText(String(character))
            expected.append(character)
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: input)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 3), .completed, input.debugDescription)
        }
    }

    @MainActor
    func testFuelEvidencePrice() { verifyFuelEvidencePrice(light: false) }

    @MainActor
    func testFuelEvidencePriceAlternateTheme() { verifyFuelEvidencePrice(light: true) }

    @MainActor
    private func verifyFuelEvidencePrice(light: Bool) {
        let app = fuelFixture(["-simulate019D"], light: light)
        let edit = app.buttons["fuel.price"]
        let input = app.textFields["fuel.amount"]
        let save = app.buttons["Save"]
        XCTAssertFalse(fuelText("Est. cost", in: app).exists)
        attach("A05-no-price")
        tapFuelControl(edit, in: app)
        XCTAssertTrue(app.buttons["My price"].waitForExistence(timeout: 5))
        attach("A05-regional")
        XCTAssertFalse(save.isEnabled)
        app.buttons["My price"].tap()
        XCTAssertTrue(input.waitForExistence(timeout: 4))
        input.tap()
        enterFuelPrice("2.00", in: input)
        XCTAssertTrue(save.isEnabled)
        attach("A05-draft")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(input.waitForNonExistence(timeout: 4))
        XCTAssertFalse(fuelText("Est. cost", in: app).exists)
        attach("A05-cancel")
        tapFuelControl(edit, in: app)
        let market = button("Market", in: app)
        tap(market, in: app)
        attach("A05-market")
        app.buttons["Toronto West"].firstMatch.tap()
        XCTAssertFalse(save.isEnabled)
        tap(button("Choose grade", in: app), in: app)
        attach("A05-grade")
        XCTAssertFalse(app.buttons["Diesel"].exists)
        app.buttons["Premium Gasoline"].firstMatch.tap()
        XCTAssertTrue(save.isEnabled)
        XCTAssertTrue(fuelText("1.700/L", in: app).waitForExistence(timeout: 6))
        attach("A05-quoted")
        save.tap()
        XCTAssertTrue(fuelText("3.47", in: app).waitForExistence(timeout: 10))
        attach("A05-saved")
        tapFuelControl(edit, in: app)
        XCTAssertTrue(app.buttons["My price"].waitForExistence(timeout: 5))
        app.buttons["My price"].tap()
        XCTAssertTrue(input.waitForExistence(timeout: 4))
        input.tap()
        input.typeText("0")
        XCTAssertFalse(save.isEnabled)
        attach("A06-invalid")
        input.typeText(XCUIKeyboardKey.delete.rawValue)
        enterFuelPrice("2.00", in: input)
        XCTAssertTrue(save.isEnabled)
        attach("A06-valid")
        save.tap()
        XCTAssertTrue(input.waitForNonExistence(timeout: 4))
        XCTAssertTrue(fuelText("4.08", in: app).waitForExistence(timeout: 4))
        attach("A06-saved")
        app.navigationBars.buttons.firstMatch.tap()
        openFuelReport(app, latest: false)
        XCTAssertTrue(fuelText("1.02 L", in: app).exists)
        XCTAssertTrue(fuelText("2.04", in: app).exists)
        attach("A06-partial")
        app.navigationBars.buttons.firstMatch.tap()
        openFuelReport(app)
        XCTAssertTrue(fuelText("4.08", in: app).exists)
        attach("A06-return")
    }

    @MainActor
    func testFuelEvidenceEmpty() { verifyFuelEvidenceEmpty(light: true) }

    @MainActor
    func testFuelEvidenceEmptyAlternateTheme() { verifyFuelEvidenceEmpty(light: false) }

    @MainActor
    private func verifyFuelEvidenceEmpty(light: Bool) {
        let app = fuelFixture([], light: light)
        attach("A09-empty")
        XCTAssertFalse(app.buttons["fuel.export"].exists)
        XCTAssertFalse(app.buttons["fuel.price"].exists)
        XCTAssertFalse(fuelText("Fuel used", in: app).exists)
        XCTAssertFalse(fuelText("Est. cost", in: app).exists)
    }
}

// DD2 native evidence journeys. Run separately from the older capability tests.
extension NX300Vehicle3DJourneyTests {
    @MainActor
    private func openRangeScan(_ app: XCUIApplication, scenario: String, theme: String, extraArguments: [String] = []) {
        continueAfterFailure = false
        app.launchArguments = ["-useMockAdapter", "-mockScanScenario", scenario,
                               "-appearance.theme", theme] + extraArguments
        app.launch()
        registerIfNeeded(app)
        app.buttons["Settings"].tap()
        let connect = app.buttons["adapter.connect"]
        if connect.waitForExistence(timeout: 3) {
            tap(connect, in: app)
            XCTAssertTrue(connect.waitForNonExistence(timeout: 6))
        }
        app.buttons["Done"].tap()
        app.buttons["garage.actions"].tap()
        app.buttons["Advanced Tools"].tap()
        let scan = button("Vehicle Capability Scan", in: app)
        XCTAssertTrue(scan.waitForExistence(timeout: 10))
        XCTAssertTrue(scan.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        scan.tap()
        XCTAssertTrue(app.buttons["capability.start"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["capability.cluster"].exists)
        XCTAssertFalse(app.switches["Check instrument cluster"].exists)
    }

    @MainActor
    private func rangeText(_ value: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", value)).firstMatch
    }

    @MainActor
    private func rangeReport(_ app: XCUIApplication, row: String, expected: String? = nil) {
        attach(row + "-ready")
        tap(app.buttons["capability.start"], in: app)
        XCTAssertTrue(app.buttons["capability.stop"].waitForExistence(timeout: 4))
        attach(row + "-progress")
        XCTAssertTrue(rangeText("Scan complete", in: app).waitForExistence(timeout: 60))
        XCTAssertTrue(rangeText("Fuel use", in: app).exists)
        attach(row + "-complete")
        if let expected {
            let result = rangeText(expected, in: app)
            for _ in 0..<4 where !result.isHittable { app.swipeUp() }
            XCTAssertTrue(result.exists, app.debugDescription)
            attach(row + "-outcome")
        }
    }

    @MainActor
    func testRangeDD2ReplyAndRetry() { verifyRangeReply(theme: "light") }

    @MainActor
    func testRangeDD2ReplyAndRetryDark() { verifyRangeReply(theme: "dark") }

    @MainActor
    private func verifyRangeReply(theme: String) {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "serviceSoon", theme: theme)
        attach("R09-ready")
        tap(app.buttons["capability.start"], in: app)
        let stop = app.buttons["capability.stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: 4))
        attach("R09-progress")
        stop.tap()
        XCTAssertTrue(rangeText("Scan stopped", in: app).waitForExistence(timeout: 10))
        sleep(4)
        XCTAssertFalse(rangeText("Scan complete", in: app).exists)
        attach("R09-stopped")
        rangeReport(app, row: "R03-R15", expected: "Dashboard range unavailable")
        verifyRangeHelp(app)
        let lastReading = rangeText("Port injection time", in: app)
        for _ in 0..<6 where !lastReading.isHittable { app.swipeUp() }
        XCTAssertTrue(lastReading.exists)
        attach("R03-Lexus-details")
        verifyRangeExport(app)
        reopenRangeScan(app)
    }

    @MainActor
    func testRangeDD2LargeText() {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "serviceSoon", theme: "light",
                      extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        rangeReport(app, row: "R04-large", expected: "Dashboard range unavailable")
        verifyRangeHelp(app)
    }

    @MainActor
    private func verifyRangeHelp(_ app: XCUIApplication) {
        let info = app.buttons["How to compare dashboard range"]
        for _ in 0..<4 where !info.isHittable { app.swipeDown() }
        XCTAssertTrue(info.exists)
        XCTAssertGreaterThanOrEqual(info.frame.size.width, 44)
        XCTAssertGreaterThanOrEqual(info.frame.size.height, 44)
        info.tap()
        XCTAssertTrue(rangeText("While parked", in: app).waitForExistence(timeout: 5))
        attach("R04-help")
        if app.buttons["Done"].exists { app.buttons["Done"].tap() }
        else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.13)).tap() }
        XCTAssertTrue(rangeText("Dashboard range unavailable", in: app).exists)
        attach("R04-return")
    }

    @MainActor
    func testRangeDD2Reopen() {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "serviceSoon", theme: "light")
        rangeReport(app, row: "R15")
        reopenRangeScan(app)
    }

    @MainActor
    private func reopenRangeScan(_ app: XCUIApplication) {
        app.navigationBars.buttons.firstMatch.tap()
        let scan = button("Vehicle Capability Scan", in: app)
        if !scan.waitForExistence(timeout: 3) {
            tap(app.buttons["garage.actions"], in: app)
            tap(app.buttons["Advanced Tools"], in: app)
        }
        tap(scan, in: app)
        XCTAssertTrue(app.buttons["capability.start"].waitForExistence(timeout: 5))
        XCTAssertFalse(rangeText("Scan complete", in: app).exists)
        XCTAssertFalse(app.switches["capability.cluster"].exists)
        attach("R15-reopened")
    }

    @MainActor
    func testRangeDD2Moving() {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "moving", theme: "light")
        tap(app.buttons["capability.start"], in: app)
        XCTAssertTrue(rangeText("Park before trying again", in: app).waitForExistence(timeout: 15))
        XCTAssertFalse(rangeText("Dashboard range unavailable", in: app).exists)
        attach("R11-moving")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testRangeDD2Outcomes() { verifyRangeOutcomes(theme: "light") }

    @MainActor
    func testRangeDD2OutcomesDark() { verifyRangeOutcomes(theme: "dark") }

    @MainActor
    private func verifyRangeOutcomes(theme: String) {
        for (row, scenario, expected) in [
            ("R02", "clusterUnsupported", "Dashboard range unavailable"),
            ("R05", "clusterNoData", "No data this time"),
            ("R06", "clusterMalformed", "Unreadable reply"),
            ("R07", "clusterRejected", "Request declined")
        ] {
            let app = XCUIApplication()
            openRangeScan(app, scenario: scenario, theme: theme)
            rangeReport(app, row: row, expected: expected)
            app.terminate()
        }
    }

    @MainActor
    func testRangeDD2Safety() {
        for (row, scenario, text) in [
            ("R10", "clusterDisconnected", "Connection lost"),
            ("R12", "clusterSpeedUnknown", "couldn’t confirm")
        ] {
            let app = XCUIApplication()
            openRangeScan(app, scenario: scenario, theme: "dark")
            tap(app.buttons["capability.start"], in: app)
            XCTAssertTrue(rangeText(text, in: app).waitForExistence(timeout: 40))
            attach(row + "-safety")
            XCTAssertFalse(rangeText("Scan complete", in: app).exists)
            if row == "R10" { XCTAssertFalse(app.buttons["capability.start"].isEnabled) }
            app.terminate()
        }
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testRangeDD2OtherCar() {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "clusterOtherCar", theme: "light")
        XCTAssertTrue(rangeText("Honda Civic", in: app).exists)
        rangeReport(app, row: "R01")
        XCTAssertFalse(rangeText("Lexus readings", in: app).exists)
        let list = app.buttons["capability.list"]
        tap(list, in: app)
        XCTAssertTrue(list.label.contains("Hide readings"))
        attach("R01-expanded")
        tap(list, in: app)
        tap(app.buttons["capability.export"], in: app)
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        attach("R01-export")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 10))
        tap(app.buttons["capability.start"], in: app)
        XCTAssertTrue(app.buttons["capability.stop"].waitForExistence(timeout: 4))
        attach("R01-retry")
    }
}


extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testRangeDD2TimeoutAndMixed() { verifyRangeTimeoutAndMixed(theme: "light") }

    @MainActor
    func testRangeDD2TimeoutAndMixedDark() { verifyRangeTimeoutAndMixed(theme: "dark") }

    @MainActor
    private func verifyRangeTimeoutAndMixed(theme: String) {
        let app = XCUIApplication()
        openRangeScan(app, scenario: "clusterTimeout", theme: theme)
        tap(app.buttons["capability.start"], in: app)
        XCTAssertTrue(rangeText("Connection lost", in: app).waitForExistence(timeout: 40))
        attach("R08-reconnect")
        let timeout = rangeText("Timed out", in: app)
        for _ in 0..<5 where !timeout.isHittable { app.swipeUp() }
        XCTAssertTrue(timeout.exists)
        XCTAssertTrue(rangeText("Dashboard range unavailable", in: app).exists)
        attach("R08-timeout")
        XCTAssertFalse(app.buttons["capability.start"].isEnabled)
        app.terminate()

        openRangeScan(app, scenario: "clusterMixed", theme: theme)
        rangeReport(app, row: "R16", expected: "Reply received")
        for status in ["No data this time", "Request declined", "Unreadable reply"] {
            XCTAssertTrue(rangeText(status, in: app).exists)
        }
        attach("R16-mixed")
        saveRangeExport(app, row: "R16")
    }
}


extension NX300Vehicle3DJourneyTests {
    @MainActor
    private func verifyRangeExport(_ app: XCUIApplication) {
        let export = app.buttons["capability.export"].firstMatch
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        let filename = app.textFields["DOCPicker.filenameTextField"]
        let save = app.buttons["Save"].firstMatch
        tap(export, in: app)
        XCTAssertTrue(save.waitForExistence(timeout: 25), app.debugDescription)
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        attach("R13-export")
        let top = app.coordinate(withNormalizedOffset: .zero)
        let from = top.withOffset(CGVector(dx: picker.frame.midX, dy: picker.frame.minY - 9))
        let to = top.withOffset(CGVector(dx: picker.frame.midX, dy: app.frame.height * 0.85))
        from.press(forDuration: 0.05, thenDragTo: to)
        if !picker.waitForNonExistence(timeout: 6), app.buttons["Browse"].exists {
            app.buttons["Browse"].tap()
            let cancel = app.buttons["Cancel"].firstMatch
            if cancel.waitForExistence(timeout: 5) { cancel.tap() }
        }
        XCTAssertTrue(picker.waitForNonExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(filename.waitForNonExistence(timeout: 5))
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        XCTAssertTrue(export.isHittable)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        attach("R13-return")
        saveRangeExport(app, row: "R14")
    }

    @MainActor
    private func saveRangeExport(_ app: XCUIApplication, row: String) {
        let export = app.buttons["capability.export"].firstMatch
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        let filename = app.textFields["DOCPicker.filenameTextField"]
        let save = app.buttons["Save"].firstMatch
        tap(export, in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 25))
        let localRoot = app.otherElements.matching(NSPredicate(format: "identifier CONTAINS %@", "com.apple.FileProvider.LocalStorage")).firstMatch
        if !localRoot.exists {
            if app.buttons["Browse"].exists { app.buttons["Browse"].tap() }
            let local = app.staticTexts["On My iPhone"].firstMatch
            XCTAssertTrue(local.waitForExistence(timeout: 10), app.debugDescription)
            local.tap()
        }
        XCTAssertTrue(localRoot.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        attach(row + "-save")
        save.tap()
        if app.buttons["Keep Both"].waitForExistence(timeout: 3) { app.buttons["Keep Both"].tap() }
        XCTAssertTrue(picker.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(filename.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        attach(row + "-return")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    private func garageNative(_ flags: [String], light: Bool, large: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-temporaryHistory", "-appearance.theme",
                               light ? "light" : "dark"] + flags
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch()
        registerIfNeeded(app)
        return app
    }

    @MainActor
    private func nativeText(_ text: String, _ app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    private func nativeHelp(_ title: String, _ evidence: String, _ app: XCUIApplication) {
        let help = app.buttons[title].firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 6))
        XCTAssertGreaterThanOrEqual(help.frame.width, 43.99)
        XCTAssertGreaterThanOrEqual(help.frame.height, 43.99)
        tap(help, in: app)
        XCTAssertTrue(nativeText(title, app).waitForExistence(timeout: 5))
        attach(evidence + "-open")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.12)).tap()
        XCTAssertTrue(nativeText(title, app).waitForNonExistence(timeout: 5))
        attach(evidence + "-closed")
    }

    @MainActor
    private func scrollGaragePage(_ app: XCUIApplication, towardsBottom: Bool) {
        let upperMargin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.33))
        let lowerMargin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.84))
        let start = towardsBottom ? lowerMargin : upperMargin
        let end = towardsBottom ? upperMargin : lowerMargin
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    @MainActor func testGarageStatusLight() { verifyGarageStatus(light: true) }
    @MainActor func testGarageStatusDark() { verifyGarageStatus(light: false) }

    @MainActor
    private func verifyGarageStatus(light: Bool) {
        continueAfterFailure = true
        for (row, flags, tank, odometer) in [
            ("G01", ["-garageStatusFixture"], "About 62%", "82,416"),
            ("G01-zero", ["-garageStatusFixture", "-garageZeroFixture"], "About 0%", "82,416"),
            ("G01-full", ["-garageStatusFixture", "-garageFullFixture"], "About 100%", "82,416"),
            ("G02", ["-garageStatusFixture", "-garageOlderFixture"], "About 62%", "82,416"),
            ("G03-tank-only", ["-garageStatusFixture", "-garageTankOnlyFixture"], "About 62%", "Unavailable"),
            ("G03-odometer-only", ["-garageStatusFixture", "-garageOdometerOnlyFixture"], "Unavailable", "82,416"),
            ("G03-both-missing", [], "Unavailable", "Unavailable")
        ] {
            let app = garageNative(flags, light: light)
            XCTAssertTrue(nativeText("Tank level", app).waitForExistence(timeout: 8), app.debugDescription)
            XCTAssertTrue(nativeText(tank, app).exists, app.debugDescription)
            XCTAssertTrue(nativeText(odometer, app).exists, app.debugDescription)
            attach(row)
            if row == "G01" {
                nativeHelp("About car readings", "G05", app)
                let monitor = app.buttons["monitor.open"]
                scrollGaragePage(app, towardsBottom: true)
                attach("G06-monitor-widget")
                tap(monitor, in: app)
                XCTAssertTrue(app.navigationBars["Monitoring status"].waitForExistence(timeout: 6))
                attach("G06-monitoring")
                app.buttons["Done"].tap()
                XCTAssertTrue(monitor.waitForExistence(timeout: 5))
                let settings = app.buttons["monitor.settings"]
                if settings.exists {
                    tap(settings, in: app)
                    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
                    attach("G06-monitor-setup")
                    app.buttons["Done"].tap()
                }
                let interactive = app.buttons["Interactive"]
                tap(interactive, in: app)
                XCTAssertEqual(interactive.value as? String, "On")
                attach("G06-inspection")
                tap(interactive, in: app)
                XCTAssertEqual(interactive.value as? String, "Off")
                attach("G06-inspection-exit")
                app.buttons["garage.actions"].tap()
                attach("G06-menu")
                app.buttons["Advanced Tools"].tap()
                XCTAssertTrue(app.navigationBars["Advanced Tools"].waitForExistence(timeout: 5))
                attach("G06-tools")
                app.buttons["Done"].tap()
                app.buttons["garage.actions"].tap()
                app.buttons["Trip History"].tap()
                XCTAssertTrue(app.navigationBars["Trip History"].waitForExistence(timeout: 5))
                attach("G06-history")
                app.navigationBars.buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["Garage"].waitForExistence(timeout: 5))
                attach("G06-return")
            }
            app.terminate()
        }
    }

    @MainActor func testGarageWeatherLight() { verifyGarageWeather(light: true) }
    @MainActor func testGarageWeatherDark() { verifyGarageWeather(light: false) }

    @MainActor
    private func verifyGarageWeather(light: Bool) {
        continueAfterFailure = false
        let app = garageNative(["-garageStatusFixture", "-garage-weather-failure"], light: light)
        let weather = app.buttons["garage.weather"].firstMatch
        XCTAssertTrue(weather.waitForExistence(timeout: 8))
        if !weather.label.contains("Local weather") {
            if app.buttons["Turn off"].exists {
                app.buttons["Turn off"].tap()
            } else {
                weather.tap()
                app.buttons["Turn off weather"].tap()
            }
        }
        attach("L01-off")
        weather.tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        attach("L01-consent")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(weather.label.contains("Local weather"))
        attach("L01-cancel")
        weather.tap()
        app.buttons["Continue"].tap()
        attach("L02-loading")
        let failed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS[c] 'Weather unavailable'"), object: weather)
        XCTAssertEqual(XCTWaiter.wait(for: [failed], timeout: 6), .completed)
        attach("L04-failed")
        weather.tap()
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS[c] 'Partly cloudy'"), object: weather)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
        attach("L04-ready")
        scrollGaragePage(app, towardsBottom: true)
        attach("G01-weather-and-monitoring")
        scrollGaragePage(app, towardsBottom: false)
        weather.tap()
        XCTAssertTrue(app.buttons["Turn off weather"].waitForExistence(timeout: 5))
        attach("L05-manage")
        app.buttons["Turn off weather"].tap()
        XCTAssertTrue(weather.label.contains("Local weather"))
        attach("L05-off")
    }

    @MainActor func testGarageWeeklyLight() { verifyGarageWeekly(light: true) }
    @MainActor func testGarageWeeklyDark() { verifyGarageWeekly(light: false) }

    @MainActor
    private func verifyGarageWeekly(light: Bool) {
        continueAfterFailure = true
        for row in ["W01", "W02", "W03", "W04", "W05", "W06", "W07", "W08", "W09", "W10"] {
            let app = garageNative(["-simulateTrip", "-garageWeeklyFixture", row], light: light)
            app.buttons["garage.actions"].tap()
            app.buttons["Trip History"].tap()
            XCTAssertTrue(app.buttons["trip.insights"].waitForExistence(timeout: 6))
            if row == "W07" {
                let older = app.buttons.matching(identifier: "trip.row").allElementsBoundByIndex.last
                if let older {
                    tap(older, in: app)
                    XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 6))
                    attach("W07-report")
                    app.buttons["report.Efficiency"].tap()
                    XCTAssertTrue(app.staticTexts["Ownership efficiency"].waitForExistence(timeout: 6))
                    attach("W07-efficiency")
                    app.navigationBars.buttons.firstMatch.tap()
                    attach("W07-history")
                } else { XCTFail("Missing older trip") }
            }
            app.buttons["trip.insights"].tap()
            XCTAssertTrue(nativeText("This week", app).waitForExistence(timeout: 8))
            attach(row)
            switch row {
            case "W04":
                XCTAssertTrue(nativeText("Finished drives with car readings", app).exists)
            case "W05":
                XCTAssertTrue(nativeText("84.00 km", app).exists)
                XCTAssertFalse(nativeText("Fuel used", app).exists)
            default:
                XCTAssertTrue(nativeText("84.00 km", app).exists)
                XCTAssertTrue(nativeText(row == "W02" ? "5.60 L" : "8.40 L", app).exists, app.debugDescription)
                if row == "W03" {
                    XCTAssertTrue(nativeText("Cost unavailable", app).exists)
                } else {
                    XCTAssertTrue(nativeText(row == "W02" ? "8.96" : "13.44", app).exists)
                }
                if row == "W02" {
                    XCTAssertTrue(nativeText("Partial estimate", app).exists)
                    nativeHelp("About this estimate", row, app)
                }
                if row == "W06" { nativeHelp("About this estimate", row, app) }
                if row == "W08" || row == "W09" {
                    XCTAssertTrue(nativeText("Fuel use and cost may be inaccurate", app).exists)
                }
                if row == "W10" { verifyWeeklyPrice(app) }
            }
            app.terminate()
        }
    }

    @MainActor
    private func verifyWeeklyPrice(_ app: XCUIApplication) {
        let edit = app.buttons["fuel.price"]
        let field = app.textFields["fuel.amount"]
        for save in [false, true] {
            tap(edit, in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 6))
            let previous = app.buttons.matching(NSPredicate(format: "label CONTAINS '1.6'")).firstMatch
            tap(previous, in: app)
            field.tap()
            let existing = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
            enterFuelPrice("1.75", in: field)
            attach(save ? "W10-save-draft" : "W10-cancel-draft")
            app.buttons[save ? "Save" : "Cancel"].tap()
            XCTAssertTrue(nativeText(save ? "14.70" : "13.44", app).waitForExistence(timeout: 6))
            attach(save ? "W10-saved" : "W10-cancelled")
        }
    }

    @MainActor
    func testGarageAccessibilitySize() {
        continueAfterFailure = false
        let app = garageNative(["-garageStatusFixture", "-simulateTrip", "-garageWeeklyFixture", "W02"], light: false, large: true)
        attach("A01-garage")
        scrollGaragePage(app, towardsBottom: true)
        XCTAssertTrue(nativeText("About 62%", app).exists)
        attach("A01-garage-scrolled")
        nativeHelp("About car readings", "A01-car-help", app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        app.buttons["trip.insights"].tap()
        XCTAssertTrue(nativeText("This week", app).waitForExistence(timeout: 8))
        attach("A01-week")
        nativeHelp("About this estimate", "A01-week-help", app)
        app.swipeUp()
        attach("A01-week-scrolled")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testTripWarmUp() {
        let app = fuelFixture(["-simulateWarmup"])
        let details = button("Trip details", in: app)
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["About trip breakdown"].exists)
        attach("Summary")
        tapFuelControl(app.buttons["fuel.price"], in: app)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 4))
        attach("Price-editor")
        app.buttons["Cancel"].tap()
        tapFuelControl(details, in: app)
        XCTAssertTrue(app.buttons["About trip breakdown"].waitForExistence(timeout: 5))
        tapFuelControl(app.buttons["Cost"].firstMatch, in: app)
        attach("Cost")
        app.buttons["Time"].firstMatch.tap()
        attach("Time")
        app.buttons["Fuel"].firstMatch.tap()
        XCTAssertTrue(fuelText("0.06 L", in: app).exists)
        attach("Fuel")
        fuelHelp("About trip breakdown", capture: "Breakdown-help", in: app)
        tapFuelControl(app.buttons["Next reading"], in: app)
        attach("Temperature")
        fuelHelp("About engine temperature", capture: "Temperature-help", in: app)
        XCTAssertTrue(fuelText("0.03 L", in: app).exists)
        fuelHelp("About readings before driving", capture: "Departure-help", in: app)
        app.swipeUp()
        attach("Before-driving")
    }
}

extension NX300Vehicle3DJourneyTests {
    @MainActor
    func testHistoryFilters() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-useMockAdapter", "-simulateTrip", "-temporaryHistory", "-simulateInsights", "-simulateHabits"]
        app.launch()
        registerIfNeeded(app)
        app.buttons["garage.actions"].tap()
        app.buttons["Trip History"].tap()
        let latest = app.buttons["trip.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: 8))
        attach("History")
        let role = app.buttons["trip.travelMode"].firstMatch
        role.tap()
        attach("Role")
        app.buttons["Driver"].tap()
        // Tap the read-only map in the middle of the card.
        latest.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()
        XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
        XCTAssertFalse(role.exists)
        attach("Report")
        app.navigationBars["Trip report"].buttons.firstMatch.tap()
        XCTAssertTrue(role.label.contains("Driver"))
        app.buttons["history.filters"].tap()
        app.buttons["history.role"].tap()
        app.buttons["Driver"].tap()
        let minimum = app.textFields["Duration (min) from"]
        minimum.tap()
        minimum.typeText("10")
        let maximum = app.textFields["Distance (km) to"]
        maximum.tap()
        maximum.typeText("12")
        app.navigationBars["Filters"].tap()
        attach("Filters")
        let apply = app.buttons["history.apply"]
        tap(apply, in: app)
        XCTAssertTrue(latest.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["trip.row"].firstMatch.waitForExistence(timeout: 5))
        attach("Filtered")
        app.buttons["Clear filters"].tap()
        XCTAssertTrue(latest.waitForExistence(timeout: 4))
        XCTAssertTrue(role.label.contains("Driver"))
    }
}
