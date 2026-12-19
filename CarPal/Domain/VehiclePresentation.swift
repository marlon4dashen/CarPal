import Foundation

enum AdapterConnectionState: Equatable, Sendable {
    case notChecked
    case disconnected
    case searching
    case connected(name: String)
    case vehicleReady(name: String)

    var isReadyForScan: Bool {
        if case .vehicleReady = self {
            return true
        }
        return false
    }
}

enum AssessmentStatus: String, Equatable, Sendable {
    case excellent = "Excellent"
    case good = "Good"
    case attentionRecommended = "Attention recommended"
    case serviceSoon = "Service soon"
    case urgentWarning = "Urgent warning"
    case partial = "Partial scan"
    case unableToAssess = "Unable to assess"
}

struct AssessmentPreview: Equatable, Sendable {
    let status: AssessmentStatus
    let scannedAt: Date
    let nextAction: String
    let quickStatus: String?
    let confidence: String?
}

extension AssessmentPreview {
    static let sample = AssessmentPreview(
        status: .good,
        scannedAt: .now.addingTimeInterval(-7_200),
        nextAction: "No immediate action required",
        quickStatus: "No issue detected",
        confidence: "Moderate"
    )
}
