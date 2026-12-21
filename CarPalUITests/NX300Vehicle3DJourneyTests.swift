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
            app.buttons["trip.latest"].tap()
            XCTAssertTrue(app.navigationBars["Trip report"].waitForExistence(timeout: 5))
            attach(full ? "weekly-trip" : "empty-trip")
            let mode = app.buttons["trip.travelMode"]
            XCTAssertTrue(mode.waitForExistence(timeout: 4))
            mode.tap()
            attach(full ? "role-menu" : "light-role-menu")
            app.buttons["Driver"].tap()
            XCTAssertTrue(app.buttons["Driver"].waitForNonExistence(timeout: 4))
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
        let details = button("Fuel details", in: app)
        if !details.isHittable { app.swipeUp() }
        details.tap()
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
        app.buttons["trip.travelMode"].tap()
        app.buttons["Passenger"].tap()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
        app.buttons["trip.travelMode"].tap()
        app.buttons["Driver"].tap()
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
