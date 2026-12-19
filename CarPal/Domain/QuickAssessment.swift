import Foundation

// Codable storage contract for pre-trip-report installations.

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
    var simulated: Bool? = nil
}
