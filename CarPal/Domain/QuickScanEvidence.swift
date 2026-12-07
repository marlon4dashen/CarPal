import Foundation

nonisolated protocol QuickScanReading: Sendable {
    func readQuickScan(
        context: QuickScanVehicleContext,
        progress: @escaping @Sendable (QuickScanStage) async -> Void
    ) async throws -> QuickScanEvidence
}

nonisolated struct QuickScanVehicleContext: Sendable {
    let savedVIN: String?
    let profileID: String?
    let profileVersion: String?
}

enum QuickScanStage: CaseIterable, Sendable {
    case checkingVehicle
    case checkingTroubleCodes
    case checkingReadiness
    case checkingFreezeFrame
    case checkingSelfTests
    case sampling
    case assessing

    var title: String {
        switch self {
        case .checkingVehicle: "Checking vehicle and speed"
        case .checkingTroubleCodes: "Reading trouble codes"
        case .checkingReadiness: "Checking emissions readiness"
        case .checkingFreezeFrame: "Looking for a fault snapshot"
        case .checkingSelfTests: "Reading ECU self-tests"
        case .sampling: "Capturing live readings"
        case .assessing: "Preparing the assessment"
        }
    }
}

enum QuickScanInterruption: Error, Equatable, Sendable {
    case vehicleMoving
    case differentVehicle
    case connectionLost

    var title: String {
        switch self {
        case .vehicleMoving: "Vehicle is moving"
        case .differentVehicle: "Different vehicle detected"
        case .connectionLost: "Vehicle connection lost"
        }
    }

    var guidance: String {
        switch self {
        case .vehicleMoving: "Park safely before starting a Quick Scan."
        case .differentVehicle: "Connect the adapter to the registered vehicle and try again."
        case .connectionLost: "Check the adapter and ignition, then try again."
        }
    }
}

nonisolated struct QuickScanEvidence: Sendable {
    var isStationaryVerified = false
    var troubleCodes: TroubleCodeReport?
    var availableCodeStates: Set<DiagnosticCodeState> = []
    var readiness: ReadinessReport?
    var freezeFrame: FreezeFrameReport?
    var mode06: Mode06Report?
    var signals: [QuickScanSignal] = []
    var limitations: [String] = []
}

nonisolated struct QuickScanSignal: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let value: Double
    let unit: String
    let precision: Int
}
