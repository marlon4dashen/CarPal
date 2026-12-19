import Foundation

enum VehicleHomeTone: Equatable, Sendable {
    case positive
    case caution
    case critical
    case neutral
}

struct AdapterStatusPresentation: Equatable, Sendable {
    let title: String
    let detail: String
    let systemImage: String
    let tone: VehicleHomeTone
    let actionTitle: String?

    init(state: AdapterConnectionState) {
        switch state {
        case .notChecked:
            title = "Adapter not checked"
            detail = "Check the Veepeak connection before scanning"
            systemImage = "bolt.horizontal.circle"
            tone = .neutral
            actionTitle = "Check"
        case .disconnected:
            title = "Adapter not found"
            detail = "Confirm it is plugged in and nearby"
            systemImage = "bolt.horizontal.circle"
            tone = .neutral
            actionTitle = "Try again"
        case .searching:
            title = "Finding adapter"
            detail = "Looking for Veepeak OBDCheck BLE"
            systemImage = "antenna.radiowaves.left.and.right"
            tone = .caution
            actionTitle = nil
        case let .connected(name):
            title = "Verifying vehicle session"
            detail = name
            systemImage = "ellipsis.circle"
            tone = .caution
            actionTitle = nil
        case let .vehicleReady(name):
            title = "Adapter connected"
            detail = name
            systemImage = "checkmark.circle.fill"
            tone = .positive
            actionTitle = nil
        }
    }
}

enum AssessmentPresentationKind: Equatable, Sendable {
    case noAssessment
    case assessed
    case unableToAssess
}

struct VehicleHomeAssessmentPresentation: Equatable, Sendable {
    let kind: AssessmentPresentationKind
    let status: String
    let confidence: String?
    let isQuickAssessment: Bool
    let scanTime: String
    let nextAction: String
    let tone: VehicleHomeTone

    init(assessment: AssessmentPreview?, now: Date = .now) {
        guard let assessment else {
            kind = .noAssessment
            status = "No scan yet"
            confidence = nil
            isQuickAssessment = false
            scanTime = "Not scanned"
            nextAction = "Run a Quick Scan"
            tone = .neutral
            return
        }

        confidence = assessment.confidence
        isQuickAssessment = assessment.quickStatus != nil
        let relativeFormatter = RelativeDateTimeFormatter()
        relativeFormatter.dateTimeStyle = .named
        relativeFormatter.unitsStyle = .full
        scanTime = relativeFormatter.localizedString(
            for: assessment.scannedAt,
            relativeTo: now
        )
        nextAction = assessment.nextAction

        if assessment.status == .unableToAssess {
            kind = .unableToAssess
            status = assessment.quickStatus ?? assessment.status.rawValue
            tone = .caution
            return
        }

        kind = .assessed
        status = assessment.quickStatus ?? assessment.status.rawValue
        tone = Self.tone(for: assessment.status)
    }

    private static func tone(for status: AssessmentStatus) -> VehicleHomeTone {
        switch status {
        case .excellent, .good:
            .positive
        case .attentionRecommended, .serviceSoon:
            .caution
        case .urgentWarning:
            .critical
        case .partial, .unableToAssess:
            .neutral
        }
    }
}

extension ScanResult {
    var garageFindings: [NX300VehicleRegion: [AssessmentFinding]] {
        guard let version = quickAssessment?.policyVersion, ["1.0.0", "1.1.0"].contains(version),
              [.attentionRecommended, .serviceSoon, .urgentWarning].contains(status) else { return [:] }
        var groups: [NX300VehicleRegion: [AssessmentFinding]] = [:]
        for finding in findings where finding.severity != .information {
            guard let region = Self.region(for: finding.title) else { continue }
            groups[region, default: []].append(finding)
        }
        return groups
    }

    // Policies 1.0.0 and 1.1.0 persist DTC findings as “code · states”. Fail closed for other titles.
    static func region(for title: String) -> NX300VehicleRegion? {
        let parts = title.components(separatedBy: " · ")
        guard parts.count == 2,
              parts[1].components(separatedBy: ", ").allSatisfy(DiagnosticCodeState.allCases.map(\.title).contains)
        else { return nil }
        switch parts[0] {
        case "P0171", "P0172", "P0300", "P0302": return .engine
        case "P0420": return .emissions
        default: return nil
        }
    }
}
