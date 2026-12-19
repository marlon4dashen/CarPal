import Foundation
import Testing
@testable import CarPal

@MainActor
struct QuickAssessmentEngineTests {
    @Test
    func cleanWarmIdleUsesNoScoreAndRetainsEvidence() throws {
        let evidence = cleanEvidence()
        let vehicleID = UUID()
        let date = Date(timeIntervalSince1970: 1_000)
        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: vehicleID, at: date)
        let details = try #require(result.quickAssessment)

        #expect(result.vehicleID == vehicleID)
        #expect(result.scannedAt == date)
        #expect(result.displayStatus == "No issue detected")
        #expect(result.score == nil)
        #expect(result.action == .noImmediateAction)
        #expect(details.context == .warmIdle)
        #expect(details.confidence == .moderate)
        #expect(!details.policyVersion.isEmpty)
        #expect(result.unavailableData.contains("Freeze-frame data was unavailable."))
        #expect(details.evidence.contains { $0.id == "codes-confirmed" && $0.detail == "None reported." })
    }

    @Test
    func freezeFrameFailureIsOnlyListedOnce() {
        var evidence = cleanEvidence()
        evidence.limitations = ["The freeze-frame response could not be read."]

        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.displayStatus == "No issue detected")
        #expect(result.unavailableData == evidence.limitations)
    }

    @Test(arguments: [
        (0.0, 86.0, QuickOperatingContext.engineOff),
        (750.0, 42.0, .warmUp),
        (750.0, 120.0, .unknown),
        (750.0, Double.nan, .unknown),
        (2_900.0, 87.0, .unknown)
    ])
    func cleanSignalsOutsideWarmIdleCannotSupportAReassuringResult(
        rpm: Double, coolant: Double, context: QuickOperatingContext
    ) {
        var evidence = cleanEvidence()
        evidence.signals = [rpmSignal(rpm), temperatureSignal(coolant)]
        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.status == (context == .unknown ? .unableToAssess : .partial))
        #expect(result.quickAssessment?.context == context)
        #expect(result.quickAssessment?.confidence == .low)
        #expect(result.action == .scanAgain)
    }

    @Test
    func eachMissingCriticalEvidenceSourcePreventsACleanResult() {
        var noSpeed = cleanEvidence()
        noSpeed.isStationaryVerified = false
        var noMIL = cleanEvidence()
        noMIL.readiness = nil
        var noConfirmed = cleanEvidence()
        noConfirmed.availableCodeStates.remove(.confirmed)
        var wrongUnits = cleanEvidence()
        wrongUnits.signals = [
            QuickScanSignal(id: "engineRPM", name: "Engine RPM", value: 750, unit: "Hz", precision: 0),
            temperatureSignal(90)
        ]

        for (evidence, expected) in [(noSpeed, AssessmentStatus.unableToAssess), (noMIL, .partial), (noConfirmed, .partial), (wrongUnits, .unableToAssess)] {
            let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())
            #expect(result.status == expected)
            #expect(result.blockingReason != nil)
        }
    }

    @Test
    func oneConfirmedCodeKeepsAllItsStatesAndOnlyItsMatchingFreezeFrame() throws {
        let code = DiagnosticTroubleCode(code: "P0171", summary: "System too lean")
        let unrelated = DiagnosticTroubleCode(code: "P0420", summary: "Catalyst efficiency")
        var evidence = cleanEvidence()
        evidence.troubleCodes = TroubleCodeReport(
            confirmed: [code], pending: [code], permanent: [code, unrelated]
        )
        evidence.freezeFrame = FreezeFrameReport(
            associatedDTC: code.code,
            values: [FreezeFrameValue(id: "engineRPM", name: "Engine RPM", value: 1_800, unit: "rpm", precision: 0)]
        )
        evidence.readiness = ReadinessReport(
            isMILOn: true, confirmedDTCCount: 1, ignitionType: .spark, monitors: []
        )

        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())
        let confirmed = try #require(result.findings.first(where: { $0.title.hasPrefix("P0171") }))
        let permanent = try #require(result.findings.first(where: { $0.title.hasPrefix("P0420") }))

        #expect(result.displayStatus == "Service soon")
        #expect(result.action == .arrangeDiagnosticInspection)
        #expect(result.findings.count == 2)
        #expect(confirmed.technicalDetail.contains("Confirmed, Pending, Permanent"))
        #expect(confirmed.technicalDetail.contains("fault snapshot"))
        #expect(!permanent.technicalDetail.contains("fault snapshot"))
    }

    @Test
    func activeMILIsReportedWhenOtherCriticalEvidenceIsMissing() {
        var evidence = QuickScanEvidence()
        evidence.isStationaryVerified = true
        evidence.readiness = ReadinessReport(
            isMILOn: true, confirmedDTCCount: 0, ignitionType: .spark, monitors: []
        )
        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.displayStatus == "Service soon")
        #expect(result.quickAssessment?.confidence == .low)
        #expect(result.findings.first?.technicalDetail.contains("MIL command: on") == true)
    }

    @Test
    func failedStationaryVerificationPreservesFindingsWithoutAssessing() {
        var evidence = cleanEvidence()
        evidence.isStationaryVerified = false
        evidence.readiness = ReadinessReport(
            isMILOn: true, confirmedDTCCount: 0, ignitionType: .spark, monitors: []
        )
        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.displayStatus == "Unable to assess")
        #expect(result.action == .scanAgain)
        #expect(result.blockingReason?.contains("stationary") == true)
        #expect(result.findings.first?.technicalDetail.contains("MIL command: on") == true)
    }

    @Test
    func retainedCodeAndKnownFailedTestStayAtAttention() {
        var evidence = cleanEvidence()
        evidence.availableCodeStates = [.permanent]
        evidence.troubleCodes = TroubleCodeReport(
            permanent: [DiagnosticTroubleCode(code: "P0171", summary: "System too lean")]
        )
        evidence.mode06 = Mode06Report(catalogVersion: "1", results: [interpretedTest(value: 60, status: .fail)])

        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.displayStatus == "Attention")
        #expect(result.action == .continueMonitoring)
        #expect(result.findings.count == 2)
        #expect(result.findings.contains { $0.technicalDetail.contains("ECU range") })
    }

    @Test(arguments: [DiagnosticCodeState.pending, .permanent])
    func weakCodeEvidenceWithMissingCriticalDataRemainsPartial(state: DiagnosticCodeState) {
        var evidence = cleanEvidence()
        let code = DiagnosticTroubleCode(code: "P0171", summary: "System too lean")
        evidence.availableCodeStates = [state]
        evidence.troubleCodes = state == .pending
            ? TroubleCodeReport(pending: [code])
            : TroubleCodeReport(permanent: [code])

        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.status == .partial)
        #expect(result.action == .scanAgain)
        #expect(result.findings.count == 1)
        #expect(result.findings.first?.title.contains(state.title) == true)
    }

    @Test
    func unknownTestsAndIncompleteReadinessAreCoverageLimits() {
        var evidence = cleanEvidence()
        evidence.mode06 = Mode06Report(catalogVersion: "1", results: [
            Mode06TestResult(
                monitorID: "A2", testID: "0B", unitAndScalingID: "7F",
                name: nil, value: nil, minimum: nil, maximum: nil, unit: nil,
                status: .uninterpreted, limitation: nil
            )
        ])
        evidence.readiness = ReadinessReport(
            isMILOn: false, confirmedDTCCount: 0, ignitionType: .spark,
            monitors: [ReadinessMonitor(id: "catalyst", name: "Catalyst", isComplete: false)]
        )

        let result = QuickAssessmentEngine().assess(evidence: evidence, vehicleID: UUID())

        #expect(result.displayStatus == "No issue detected")
        #expect(result.quickAssessment?.confidence == .moderate)
        #expect(result.findings.isEmpty)
        #expect(result.unavailableData.contains { $0.contains("not ready") })
        #expect(result.unavailableData.contains { $0.contains("could not be interpreted") })
    }

    @Test func exportedScanMarksMockAndRetainsSensorUnits() throws {
        let result = QuickAssessmentEngine().assess(evidence: cleanEvidence(), vehicleID: UUID(), simulated: true)
        let report = QuickScanDiagnostics(result)
        #expect(report.source == "simulated")
        #expect(report.readings["engineRPM"] == "750 rpm")
        #expect(report.readings["coolantTemperature"] == "90 °C")
        #expect(report.selfTests["pass"] == 1)
        #expect(report.faultCodes.count == 3)
    }

    @Test func warmUpShowsOnlyVerifiedChecksAndPreservesWarnings() {
        var evidence = cleanEvidence()
        evidence.signals = [rpmSignal(850), temperatureSignal(52)]
        evidence.mode06 = nil
        evidence.limitations = ["The freeze-frame response could not be read."]
        let engine = QuickAssessmentEngine()
        let result = engine.assess(evidence: evidence, vehicleID: UUID())
        #expect(result.displayStatus == "Partial scan")
        #expect(result.summary.contains("No confirmed fault codes"))
        #expect(result.summary.contains("light was off"))
        #expect(result.blockingReason?.contains("warming up") == true)
        evidence.readiness = nil
        let missing = engine.assess(evidence: evidence, vehicleID: UUID())
        #expect(!missing.summary.contains("light was off"))
        #expect(missing.blockingReason?.contains("light status was unavailable") == true)
        evidence.readiness = ReadinessReport(isMILOn: true, confirmedDTCCount: 0, ignitionType: .spark, monitors: [])
        #expect(engine.assess(evidence: evidence, vehicleID: UUID()).status == .serviceSoon)
    }

    private func cleanEvidence() -> QuickScanEvidence {
        QuickScanEvidence(
            isStationaryVerified: true,
            troubleCodes: TroubleCodeReport(),
            availableCodeStates: Set(DiagnosticCodeState.allCases),
            readiness: ReadinessReport(
                isMILOn: false, confirmedDTCCount: 0, ignitionType: .spark,
                monitors: [ReadinessMonitor(id: "catalyst", name: "Catalyst", isComplete: true)]
            ),
            mode06: Mode06Report(catalogVersion: "1", results: [interpretedTest(value: 24, status: .pass)]),
            signals: [rpmSignal(750), temperatureSignal(90)]
        )
    }

    private func rpmSignal(_ value: Double) -> QuickScanSignal {
        .init(id: "engineRPM", name: "Engine RPM", value: value, unit: "rpm", precision: 0)
    }

    private func temperatureSignal(_ value: Double) -> QuickScanSignal {
        .init(id: "coolantTemperature", name: "Coolant temperature", value: value, unit: "°C", precision: 0)
    }

    private func interpretedTest(value: Double, status: Mode06ResultStatus) -> Mode06TestResult {
        Mode06TestResult(
            monitorID: "01", testID: "01", unitAndScalingID: "0B",
            name: "Catalyst self-test", value: value, minimum: 10, maximum: 50,
            unit: "count", status: status, limitation: nil
        )
    }
}
