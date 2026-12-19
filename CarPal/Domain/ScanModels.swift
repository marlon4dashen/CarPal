import Foundation

nonisolated struct DiagnosticTroubleCode: Codable, Equatable, Sendable {
    let code: String
    let summary: String

    nonisolated init(code: String, summary: String) {
        self.code = code
        self.summary = summary
    }
}

enum FindingSeverity: String, Codable, Equatable, Sendable {
    case information
    case attention
    case urgent
}

struct AssessmentFinding: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let detail: String
    let whyItMatters: String
    let severity: FindingSeverity
    let technicalDetail: String

    init(
        id: UUID = UUID(),
        title: String,
        detail: String,
        whyItMatters: String,
        severity: FindingSeverity,
        technicalDetail: String
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.whyItMatters = whyItMatters
        self.severity = severity
        self.technicalDetail = technicalDetail
    }
}

enum AssessmentAction: String, Codable, Equatable, Sendable {
    case noImmediateAction
    case continueMonitoring
    case scheduleRoutineService
    case arrangeDiagnosticInspection
    case stopDrivingWhenSafe
    case scanAgain

    var title: String {
        switch self {
        case .noImmediateAction: "No immediate action required"
        case .continueMonitoring: "Continue monitoring"
        case .scheduleRoutineService: "Schedule routine service"
        case .arrangeDiagnosticInspection: "Book a diagnostic inspection"
        case .stopDrivingWhenSafe: "Stop driving when safe"
        case .scanAgain: "Scan again"
        }
    }
}

struct ScanResult: Identifiable, Equatable, Sendable {
    let id: UUID
    let vehicleID: UUID
    let scannedAt: Date
    let status: AssessmentStatus
    let score: Int?
    let completeness: Double
    let summary: String
    let whyItMatters: String
    let action: AssessmentAction
    let findings: [AssessmentFinding]
    let unavailableData: [String]
    let technicalSummary: String
    let blockingReason: String?
    let quickAssessment: QuickAssessmentDetails?

    nonisolated init(
        id: UUID,
        vehicleID: UUID,
        scannedAt: Date,
        status: AssessmentStatus,
        score: Int?,
        completeness: Double,
        summary: String,
        whyItMatters: String,
        action: AssessmentAction,
        findings: [AssessmentFinding],
        unavailableData: [String],
        technicalSummary: String,
        blockingReason: String?,
        quickAssessment: QuickAssessmentDetails? = nil
    ) {
        self.id = id
        self.vehicleID = vehicleID
        self.scannedAt = scannedAt
        self.status = status
        self.score = score
        self.completeness = completeness
        self.summary = summary
        self.whyItMatters = whyItMatters
        self.action = action
        self.findings = findings
        self.unavailableData = unavailableData
        self.technicalSummary = technicalSummary
        self.blockingReason = blockingReason
        self.quickAssessment = quickAssessment
    }

    var isAssessed: Bool { status != .unableToAssess }

    var displayStatus: String {
        guard quickAssessment != nil else { return status.rawValue }
        switch status {
        case .excellent, .good: return "No issue detected"
        case .attentionRecommended: return "Attention"
        case .urgentWarning: return "Urgent"
        case .partial, .serviceSoon, .unableToAssess: return status.rawValue
        }
    }
}
