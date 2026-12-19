import Foundation
import Testing
@testable import CarPal

struct VehicleHomePresentationTests {
    @Test
    func garageUsesExactCodeAndState() {
        #expect(ScanResult.region(for: "P0171 · Confirmed") == .engine)
        #expect(ScanResult.region(for: "P0300 · Pending, Permanent") == .engine)
        #expect(ScanResult.region(for: "P0420 · Confirmed") == .emissions)
        #expect(ScanResult.region(for: "P01710 · Confirmed") == nil)
        #expect(ScanResult.region(for: "P0171 · Unknown") == nil)
        #expect(ScanResult.region(for: "Check engine light commanded on") == nil)
    }

    @Test(
        "Only a vehicle-ready adapter permits scanning",
        arguments: [
            (AdapterConnectionState.notChecked, false),
            (.disconnected, false),
            (.searching, false),
            (.connected(name: "Veepeak OBDCheck BLE"), false),
            (.vehicleReady(name: "Veepeak OBDCheck BLE"), true)
        ]
    )
    func scanReadiness(state: AdapterConnectionState, expected: Bool) {
        #expect(state.isReadyForScan == expected)
    }

    @Test
    func uncheckedAdapterOffersAnExplicitConnectionCheck() {
        let presentation = AdapterStatusPresentation(state: .notChecked)

        #expect(presentation.title == "Adapter not checked")
        #expect(presentation.actionTitle == "Check")
        #expect(presentation.tone == .neutral)
    }

    @Test
    func failedCheckIsDifferentFromNeverChecked() {
        let presentation = AdapterStatusPresentation(state: .disconnected)

        #expect(presentation.title == "Adapter not found")
        #expect(presentation.actionTitle == "Try again")
    }

    @Test
    func connectedAdapterIsStillVerifyingVehicleSession() {
        let presentation = AdapterStatusPresentation(
            state: .connected(name: "Veepeak OBDCheck BLE")
        )

        #expect(presentation.title == "Verifying vehicle session")
        #expect(presentation.detail == "Veepeak OBDCheck BLE")
        #expect(presentation.tone == .caution)
    }

    @Test
    func vehicleReadyAdapterIncludesItsNameAndPositiveTone() {
        let presentation = AdapterStatusPresentation(
            state: .vehicleReady(name: "Veepeak OBDCheck BLE")
        )

        #expect(presentation.title == "Adapter connected")
        #expect(presentation.detail == "Veepeak OBDCheck BLE")
        #expect(presentation.tone == .positive)
    }

}
