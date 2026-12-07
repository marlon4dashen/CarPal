import Foundation

nonisolated enum QuickOperatingContext: String, Codable, Equatable, Sendable {
    case engineOff = "Engine off"
    case warmUp = "Warm-up"
    case warmIdle = "Warm idle"
    case unknown = "Unknown"
}

nonisolated enum QuickAssessmentConfidence: String, Codable, Equatable, Sendable {
    case low = "Low"
    case moderate = "Moderate"
    case high = "High"
}

nonisolated struct QuickAssessmentEvidenceItem: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let detail: String
}

nonisolated struct QuickAssessmentDetails: Codable, Equatable, Sendable {
    let policyVersion: String
    let context: QuickOperatingContext
    let confidence: QuickAssessmentConfidence
    let evidence: [QuickAssessmentEvidenceItem]
}

struct QuickAssessmentEngine: Sendable {
    private static let policyVersion = "1.0.0"

    func assess(evidence: QuickScanEvidence, vehicleID: UUID, at date: Date = .now) -> ScanResult {
        let signals = evidence.signals.filter { $0.value.isFinite }
        let context = operatingContext(signals, isStationaryVerified: evidence.isStationaryVerified)
        let codes = codeEvidence(from: evidence)
        let readiness = evidence.readiness
        let tests = evidence.mode06?.results ?? []
        let interpretedTests = tests.filter(Self.hasInterpretableLimits)
        let failedTests = interpretedTests.filter { $0.status == .fail }
        var findings = codeFindings(codes, freezeFrame: evidence.freezeFrame)
        let hasConfirmedCode = codes.contains { $0.states.contains(.confirmed) }
        let confirmedCount = readiness?.confirmedDTCCount ?? 0
        let milOn = readiness?.isMILOn == true
        if !hasConfirmedCode, milOn || confirmedCount > 0 {
            findings.insert(Self.indicatorFinding(milOn: milOn, count: confirmedCount), at: 0)
        }
        var seenTestFailures: Set<String> = []
        for test in failedTests where seenTestFailures.insert(test.id).inserted {
            findings.append(Self.selfTestFinding(test))
        }

        let hasCriticalEvidence = evidence.isStationaryVerified
            && context == .warmIdle
            && evidence.troubleCodes != nil
            && evidence.availableCodeStates.contains(.confirmed)
            && readiness?.isMILOn == false
            && readiness?.confirmedDTCCount == 0
        let limitations = coverageLimitations(
            evidence, context: context, unrecognizedTests: tests.count - interpretedTests.count
        )
        let decision = Self.decision(
            isStationaryVerified: evidence.isStationaryVerified,
            confirmedEvidence: hasConfirmedCode || milOn || confirmedCount > 0,
            hasFindings: !findings.isEmpty,
            hasFailedSelfTest: !failedTests.isEmpty,
            hasCriticalEvidence: hasCriticalEvidence
        )
        let confidence = confidence(for: decision.status, context: context, limitations: limitations)
        let items = evidenceItems(from: evidence, signals: signals)
        return ScanResult(
            id: UUID(),
            vehicleID: vehicleID,
            scannedAt: date,
            status: decision.status,
            score: nil,
            completeness: Double([
                evidence.isStationaryVerified,
                context != .unknown,
                evidence.troubleCodes != nil && evidence.availableCodeStates.contains(.confirmed),
                readiness != nil
            ].count(where: { $0 })) / 4,
            summary: decision.summary,
            whyItMatters: decision.explanation,
            action: decision.action,
            findings: findings,
            unavailableData: limitations,
            technicalSummary: items.map { "\($0.title): \($0.detail)" }.joined(separator: "\n"),
            blockingReason: decision.blockingReason,
            quickAssessment: QuickAssessmentDetails(
                policyVersion: Self.policyVersion,
                context: context,
                confidence: confidence,
                evidence: items
            )
        )
    }

    private func operatingContext(_ signals: [QuickScanSignal], isStationaryVerified: Bool) -> QuickOperatingContext {
        guard isStationaryVerified,
              let rpm = signals.first(where: { $0.id == "engineRPM" && $0.unit == "rpm" })?.value else {
            return .unknown
        }
        if rpm == 0 { return .engineOff }
        guard (400...1_200).contains(rpm),
              let coolant = signals.first(where: { $0.id == "coolantTemperature" && $0.unit == "°C" })?.value,
              (-40...110).contains(coolant) else { return .unknown }

        // These generic boundaries classify the snapshot for coverage only.
        return coolant < 70 ? .warmUp : .warmIdle
    }

    private func confidence(
        for status: AssessmentStatus, context: QuickOperatingContext, limitations: [String]
    ) -> QuickAssessmentConfidence {
        if status == .unableToAssess || context == .unknown { return .low }
        return limitations.isEmpty ? .high : .moderate
    }

    private struct CodeEvidence {
        let code: DiagnosticTroubleCode
        var states: [DiagnosticCodeState]
    }

    private func codeEvidence(from evidence: QuickScanEvidence) -> [CodeEvidence] {
        guard let report = evidence.troubleCodes else { return [] }
        var codes: [CodeEvidence] = []
        for state in DiagnosticCodeState.allCases where evidence.availableCodeStates.contains(state) {
            for code in report.codes(for: state) {
                if let index = codes.firstIndex(where: { $0.code.code == code.code }) {
                    if !codes[index].states.contains(state) { codes[index].states.append(state) }
                } else {
                    codes.append(CodeEvidence(code: code, states: [state]))
                }
            }
        }
        return codes
    }

    private func codeFindings(_ codes: [CodeEvidence], freezeFrame: FreezeFrameReport?) -> [AssessmentFinding] {
        codes.map { observation in
            let states = observation.states.map(\.title).joined(separator: ", ")
            let code = observation.code
            var reference = "ECU trouble code \(code.code). Reported states: \(states)."
            if let freezeFrame, freezeFrame.associatedDTC == code.code {
                let values = freezeFrame.values.filter { $0.value.isFinite }.map {
                    "\($0.name): \(Self.reading($0.value, unit: $0.unit, precision: $0.precision))"
                }
                reference += " The ECU linked a fault snapshot to this code."
                if !values.isEmpty { reference += " \(values.joined(separator: ", "))." }
            }
            let explanation: String
            if observation.states.contains(.confirmed) {
                explanation = "The ECU confirmed this code. A diagnostic inspection can help determine the cause."
            } else if observation.states.contains(.pending) {
                explanation = "A pending code is a reason to monitor or repeat the scan. The ECU has yet to confirm it."
            } else {
                explanation = "A retained permanent code records earlier diagnostic evidence. It can persist after the original condition clears."
            }
            return AssessmentFinding(
                title: "\(code.code) · \(states)",
                detail: code.summary,
                whyItMatters: explanation,
                severity: .attention,
                technicalDetail: reference
            )
        }
    }

    private static func indicatorFinding(milOn: Bool, count: Int) -> AssessmentFinding {
        AssessmentFinding(
            title: milOn ? "Check engine light commanded on" : "ECU reports confirmed trouble codes",
            detail: milOn ? "The ECU reported an active malfunction indicator command."
                : "The ECU reported a confirmed-code count of \(count).",
            whyItMatters: "This ECU warning warrants a diagnostic inspection to identify the cause.",
            severity: .attention,
            technicalDetail: "Readiness and MIL response. MIL command: \(milOn ? "on" : "off"). Confirmed code count: \(count)."
        )
    }

    private static func hasInterpretableLimits(_ test: Mode06TestResult) -> Bool {
        guard test.status != .uninterpreted, test.name != nil, test.unit != nil,
              let value = test.value, value.isFinite,
              let minimum = test.minimum, minimum.isFinite,
              let maximum = test.maximum, maximum.isFinite,
              minimum <= maximum else { return false }
        return ((minimum...maximum).contains(value)) == (test.status == .pass)
    }

    private static func selfTestFinding(_ test: Mode06TestResult) -> AssessmentFinding {
        let result = selfTestReading(test)
        return AssessmentFinding(
            title: test.name ?? "ECU self-test outside limits",
            detail: "The ECU self-test result was outside the reported range.",
            whyItMatters: "Repeat the scan or ask a technician to review the result if it persists.",
            severity: .attention,
            technicalDetail: "Mode 06 test \(test.id). \(result)"
        )
    }

    private static func selfTestReading(_ test: Mode06TestResult) -> String {
        guard let value = test.value, let minimum = test.minimum, let maximum = test.maximum else { return "" }
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))
        let unit = test.unit.map { " \($0)" } ?? ""
        return "Measured \(value.formatted(format))\(unit). ECU range \(minimum.formatted(format))–\(maximum.formatted(format))\(unit)."
    }

    private func coverageLimitations(
        _ evidence: QuickScanEvidence, context: QuickOperatingContext, unrecognizedTests: Int
    ) -> [String] {
        var limitations = evidence.limitations
        if !evidence.isStationaryVerified { limitations.append("Stationary operation could not be verified.") }
        switch context {
        case .engineOff: limitations.append("The engine was off, limiting coverage of running conditions.")
        case .warmUp: limitations.append("The engine was warming up, limiting coverage of warm-idle conditions.")
        case .unknown: limitations.append("There was insufficient evidence to classify the operating context.")
        case .warmIdle: break
        }
        for state in DiagnosticCodeState.allCases
        where evidence.troubleCodes == nil || !evidence.availableCodeStates.contains(state) {
            limitations.append("\(state.title) trouble codes could not be verified.")
        }
        if let readiness = evidence.readiness {
            if readiness.monitors.isEmpty {
                limitations.append("No supported readiness monitors were reported.")
            } else if readiness.incompleteMonitorCount > 0 {
                limitations.append("\(readiness.incompleteMonitorCount) reported readiness monitor(s) were not ready.")
            }
        } else {
            limitations.append("Check engine light command and emissions readiness could not be verified.")
        }
        if evidence.freezeFrame == nil,
           !limitations.contains(where: { $0.localizedCaseInsensitiveContains("freeze-frame") }) {
            limitations.append("Freeze-frame data was unavailable.")
        }
        if evidence.mode06 == nil || evidence.mode06?.results.isEmpty == true {
            limitations.append("No ECU self-test results were available.")
        } else if unrecognizedTests > 0 {
            limitations.append("\(unrecognizedTests) ECU self-test result(s) could not be interpreted.")
        }
        return limitations.reduce(into: []) { result, entry in
            if !result.contains(entry) { result.append(entry) }
        }
    }

    private func evidenceItems(
        from evidence: QuickScanEvidence,
        signals: [QuickScanSignal]
    ) -> [QuickAssessmentEvidenceItem] {
        let stationary = QuickAssessmentEvidenceItem(
            id: "stationary",
            title: "Stationary check",
            detail: evidence.isStationaryVerified ? "The vehicle reported zero speed at the recorded checks."
                : "Stationary operation could not be verified."
        )
        var items = [stationary]
        if let report = evidence.troubleCodes {
            for state in DiagnosticCodeState.allCases where evidence.availableCodeStates.contains(state) {
                let codes = report.codes(for: state).map(\.code).joined(separator: ", ")
                items.append(.init(
                    id: "codes-\(state.rawValue)", title: "\(state.title) trouble codes",
                    detail: codes.isEmpty ? "None reported." : codes
                ))
            }
        }
        if let readiness = evidence.readiness {
            let mil = readiness.isMILOn ? "on" : "off"
            items.append(.init(
                id: "readiness", title: "Check engine light and readiness",
                detail: "MIL command \(mil). Confirmed code count \(readiness.confirmedDTCCount). Ready monitors \(readiness.completedMonitorCount) of \(readiness.monitors.count) reported."
            ))
        }
        if let frame = evidence.freezeFrame {
            let code = frame.associatedDTC.map { "Associated code \($0)." } ?? "The ECU supplied no associated code."
            let values = frame.values.filter { $0.value.isFinite }.map {
                "\($0.name): \(Self.reading($0.value, unit: $0.unit, precision: $0.precision))"
            }
            items.append(.init(id: "freeze-frame", title: "Fault snapshot", detail: ([code] + values).joined(separator: " ")))
        }
        for (index, test) in (evidence.mode06?.results ?? []).enumerated() {
            let detail = Self.hasInterpretableLimits(test)
                ? "Mode 06 · \(test.status == .pass ? "Pass" : "Outside limits"). \(Self.selfTestReading(test))"
                : "Mode 06 test \(test.id). Uninterpreted."
            items.append(.init(
                id: "test-\(index)-\(test.id)", title: test.name ?? "ECU self-test",
                detail: detail
            ))
        }
        items += signals.enumerated().map { index, signal in
            .init(
                id: "signal-\(index)-\(signal.id)", title: signal.name,
                detail: Self.reading(signal.value, unit: signal.unit, precision: signal.precision)
            )
        }
        return items
    }

    private static func reading(_ value: Double, unit: String, precision: Int) -> String {
        let formatted = value.formatted(.number.precision(.fractionLength(max(0, min(precision, 4)))))
        return unit.isEmpty ? formatted : "\(formatted) \(unit)"
    }

    private static func decision(
        isStationaryVerified: Bool, confirmedEvidence: Bool, hasFindings: Bool,
        hasFailedSelfTest: Bool, hasCriticalEvidence: Bool
    ) -> (
        status: AssessmentStatus, summary: String, explanation: String,
        action: AssessmentAction, blockingReason: String?
    ) {
        if !isStationaryVerified {
            return (.unableToAssess, "Stationary operation could not be verified.",
                    "Park safely and try the scan again.", .scanAgain,
                    "Quick Scan requires a verified stationary vehicle.")
        }
        if confirmedEvidence {
            return (.serviceSoon, "The vehicle reported confirmed diagnostic evidence.",
                    "The ECU evidence points to a condition worth inspecting.", .arrangeDiagnosticInspection, nil)
        }
        if hasFailedSelfTest || (hasFindings && hasCriticalEvidence) {
            return (.attentionRecommended, "The snapshot contains diagnostic evidence worth monitoring.",
                    "Review the evidence and repeat the check if the condition persists.", .continueMonitoring, nil)
        }
        if hasCriticalEvidence {
            return (.good, "No issue detected in the evidence checked.",
                    "This stationary snapshot covers standard OBD-accessible powertrain and emissions evidence.", .noImmediateAction, nil)
        }
        return (.unableToAssess, "This scan did not collect enough evidence for an assessment.",
                "Park safely, keep the adapter connected, and try again at warm idle.", .scanAgain,
                "A warm-idle snapshot with valid trouble-code and MIL evidence is needed.")
    }
}
