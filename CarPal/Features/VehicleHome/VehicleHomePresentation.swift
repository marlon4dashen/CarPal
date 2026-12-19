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
            detail = "Check the Veepeak connection to use diagnostics"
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

extension ScanResult {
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
