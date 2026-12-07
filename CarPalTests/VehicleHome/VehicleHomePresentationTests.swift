import Foundation
import Testing
@testable import CarPal

struct VehicleHomePresentationTests {
    @Test
    func homeExposesTwoNamedWorkspaces() {
        #expect(VehicleHomeWorkspace.allCases.map(\.title) == ["Scans", "Diagnostic Tools"])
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

        #expect(presentation.title == "Vehicle ready")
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
