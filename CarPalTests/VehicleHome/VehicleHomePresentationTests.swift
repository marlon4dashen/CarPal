import Foundation
import Testing
@testable import CarPal

struct VehicleHomePresentationTests {
    @Test
    func garageGroupsSavedCodesWithoutInferringMissingSystems() {
        var evidence = QuickScanEvidence(isStationaryVerified: true)
        evidence.troubleCodes = TroubleCodeReport(
            confirmed: [.init(code: "P0171", summary: "Lean"), .init(code: "P0420", summary: "Catalyst")],
            pending: [.init(code: "P0300", summary: "Misfire"), .init(code: "P9999", summary: "Unknown")]
        )
        evidence.availableCodeStates = Set(DiagnosticCodeState.allCases)
        let engine = QuickAssessmentEngine()
        let id = UUID()
        let saved = engine.assess(evidence: evidence, vehicleID: id)
        #expect(saved.garageFindings[.engine]?.count == 2)
        #expect(saved.garageFindings[.emissions]?.count == 1)
        #expect(saved.garageFindings.count == 2)
        evidence.isStationaryVerified = false
        #expect(engine.assess(evidence: evidence, vehicleID: id).garageFindings.isEmpty)
    }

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

    @Test
    func missingAssessmentPromptsQuickScan() {
        let presentation = VehicleHomeAssessmentPresentation(assessment: nil)

        #expect(presentation.kind == .noAssessment)
        #expect(presentation.confidence == nil)
        #expect(!presentation.isQuickAssessment)
        #expect(presentation.scanTime == "Not scanned")
        #expect(presentation.nextAction == "Run a Quick Scan")
    }

    @Test
    func quickAssessmentShowsStatusConfidenceAndActionTogether() {
        let assessment = AssessmentPreview(
            status: .serviceSoon,
            scannedAt: Date(timeIntervalSince1970: 1_700_000_000),
            nextAction: "Book an inspection this week",
            quickStatus: "Service soon",
            confidence: "Moderate"
        )

        let presentation = VehicleHomeAssessmentPresentation(
            assessment: assessment,
            now: Date(timeIntervalSince1970: 1_700_003_600)
        )

        #expect(presentation.kind == .assessed)
        #expect(presentation.status == "Service soon")
        #expect(presentation.confidence == "Moderate")
        #expect(presentation.isQuickAssessment)
        #expect(presentation.nextAction == "Book an inspection this week")
        #expect(presentation.tone == .caution)
    }

    @Test
    func insufficientQuickAssessmentShowsLowConfidence() {
        let assessment = AssessmentPreview(
            status: .unableToAssess,
            scannedAt: Date(timeIntervalSince1970: 1_700_000_000),
            nextAction: "Scan again with the engine running",
            quickStatus: "Unable to assess",
            confidence: "Low"
        )

        let presentation = VehicleHomeAssessmentPresentation(assessment: assessment)

        #expect(presentation.kind == .unableToAssess)
        #expect(presentation.status == "Unable to assess")
        #expect(presentation.confidence == "Low")
        #expect(presentation.tone == .caution)
    }

    @Test(
        "Assessment statuses map to conservative visual tones",
        arguments: [
            (AssessmentStatus.excellent, VehicleHomeTone.positive),
            (.good, .positive),
            (.attentionRecommended, .caution),
            (.serviceSoon, .caution),
            (.urgentWarning, .critical)
        ]
    )
    func statusTone(status: AssessmentStatus, expectedTone: VehicleHomeTone) {
        let assessment = AssessmentPreview(
            status: status,
            scannedAt: .now,
            nextAction: "Follow the recommended action",
            quickStatus: nil,
            confidence: nil
        )

        #expect(
            VehicleHomeAssessmentPresentation(assessment: assessment).tone
                == expectedTone
        )
    }
}
