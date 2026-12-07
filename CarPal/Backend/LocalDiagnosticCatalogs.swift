import Foundation

enum LocalDiagnosticCatalogError: Error, Equatable, Sendable {
    case unavailable
}

nonisolated struct LocalDiagnosticCatalog<Entry: Decodable & Sendable>: Decodable, Sendable {
    private let schemaVersion: String
    let catalogVersion: String
    let fallbackSummary: String?
    let entries: [Entry]

    static func load(_ name: String, from bundle: Bundle) throws -> Self {
        let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Resources")
            ?? bundle.url(forResource: name, withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder.carPalAPI().decode(Self.self, from: data),
              catalog.schemaVersion == "1",
              !catalog.catalogVersion.isEmpty else {
            throw LocalDiagnosticCatalogError.unavailable
        }
        return catalog
    }
}

nonisolated struct DTCCatalogEntry: Decodable, Sendable {
    let code: String
    let summary: String
}

nonisolated struct LiveDataCatalogEntry: Decodable, Sendable {
    let id: String
    let pid: String
    let name: String
    let unit: String
    let byteCount: Int
    let transform: LiveDataTransform
    let precision: Int
    let pollIntervalMs: Int
    let profileIds: [String]

    var isValid: Bool {
        let expectedSize = transform.kind == .unsigned8 ? 1 : 2
        return pid.count == 2
            && UInt8(pid, radix: 16) != nil
            && pid == pid.uppercased()
            && byteCount == expectedSize
            && transform.scale.isFinite
            && transform.offset.isFinite
            && (0...3).contains(precision)
            && (100...10_000).contains(pollIntervalMs)
    }

    var signal: LiveDataSignal {
        LiveDataSignal(
            id: id, mode: 1, pid: pid, command: "01\(pid)", responseMode: "41",
            name: name, unit: unit, byteCount: byteCount, transform: transform,
            precision: precision, pollIntervalMs: pollIntervalMs
        )
    }
}

nonisolated struct Mode06CatalogEntry: Decodable, Sendable {
    let monitorId: String
    let testId: String
    let unitAndScalingId: String
    let name: String
    let unit: String
    let scale: Double
    let offset: Double
    let profileIds: [String]

    func matches(_ profileID: String?, ids: (monitor: String, test: String, scaling: String)) -> Bool {
        guard let profileID else { return false }
        return profileIds.contains(profileID)
            && monitorId == ids.monitor
            && testId == ids.test
            && unitAndScalingId == ids.scaling
    }
}
