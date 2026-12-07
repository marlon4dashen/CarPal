import Foundation

struct APIRawTroubleCodeResponses: Codable, Equatable, Sendable {
    let confirmed: String
    let pending: String
    let permanent: String
}

struct APITroubleCodeParseRequest: Codable, Equatable, Sendable {
    let schemaVersion: String
    let responses: APIRawTroubleCodeResponses

    nonisolated init(responses: APIRawTroubleCodeResponses, schemaVersion: String = "1") {
        self.schemaVersion = schemaVersion
        self.responses = responses
    }
}

struct APIParsedDiagnosticCode: Codable, Equatable, Sendable {
    let code: String
    let summary: String
    let state: DiagnosticCodeState
}

struct APITroubleCodeParseResponse: Codable, Equatable, Sendable {
    let schemaVersion: String
    let catalogVersion: String
    let codes: [APIParsedDiagnosticCode]

    nonisolated var report: TroubleCodeReport {
        TroubleCodeReport(
            confirmed: domainCodes(for: .confirmed),
            pending: domainCodes(for: .pending),
            permanent: domainCodes(for: .permanent)
        )
    }

    private nonisolated func domainCodes(
        for requestedState: DiagnosticCodeState
    ) -> [DiagnosticTroubleCode] {
        codes.compactMap { item in
            let matches = switch (item.state, requestedState) {
            case (.confirmed, .confirmed), (.pending, .pending), (.permanent, .permanent): true
            default: false
            }
            guard matches else { return nil }
            return DiagnosticTroubleCode(code: item.code, summary: item.summary)
        }
    }
}

struct APIReadinessParseRequest: Codable, Equatable, Sendable {
    let schemaVersion: String
    let response: String

    init(response: String, schemaVersion: String = "1") {
        self.schemaVersion = schemaVersion
        self.response = response
    }
}

enum APIReadinessIgnitionType: String, Codable, Equatable, Sendable {
    case spark
    case compression
}

struct APIReadinessMonitor: Codable, Equatable, Sendable {
    let id: String
    let name: String
    let isComplete: Bool
}

struct APIReadinessParseResponse: Codable, Equatable, Sendable {
    let schemaVersion: String
    let isMILOn: Bool
    let confirmedDTCCount: Int
    let ignitionType: APIReadinessIgnitionType
    let monitors: [APIReadinessMonitor]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case isMILOn = "isMilOn"
        case confirmedDTCCount = "confirmedDtcCount"
        case ignitionType
        case monitors
    }

    nonisolated var report: ReadinessReport {
        let domainIgnitionType: ReadinessIgnitionType = switch ignitionType {
        case .spark: .spark
        case .compression: .compression
        }
        return ReadinessReport(
            isMILOn: isMILOn,
            confirmedDTCCount: confirmedDTCCount,
            ignitionType: domainIgnitionType,
            monitors: monitors.map {
                ReadinessMonitor(id: $0.id, name: $0.name, isComplete: $0.isComplete)
            }
        )
    }
}

struct APILiveDataManifestRequest: Codable, Equatable, Sendable {
    let schemaVersion: String
    let purpose: String
    let supportedPIDs: [String]
    let supportedTransforms: [LiveDataTransformKind]
    let profileID: String?
    let profileVersion: String?

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case purpose
        case supportedPIDs = "supportedPids"
        case supportedTransforms
        case profileID = "profileId"
        case profileVersion
    }

    init(
        supportedPIDs: [String],
        supportedTransforms: [LiveDataTransformKind] = [.unsigned8, .unsigned16BE],
        profileID: String? = nil,
        profileVersion: String? = nil,
        schemaVersion: String = "1"
    ) {
        self.schemaVersion = schemaVersion
        purpose = "standalone_live_data"
        self.supportedPIDs = supportedPIDs
        self.supportedTransforms = supportedTransforms
        self.profileID = profileID
        self.profileVersion = profileVersion
    }
}

struct APILiveDataManifestResponse: Codable, Equatable, Sendable {
    let schemaVersion: String
    let manifestID: String
    let catalogVersion: String
    let profileID: String?
    let profileVersion: String?
    let signals: [LiveDataSignal]
    let limitations: [String]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case manifestID = "manifestId"
        case catalogVersion
        case profileID = "profileId"
        case profileVersion
        case signals
        case limitations
    }

    nonisolated var manifest: LiveDataManifest {
        LiveDataManifest(
            id: manifestID,
            catalogVersion: catalogVersion,
            signals: signals,
            limitations: limitations
        )
    }
}

struct APIMode06ParseRequest: Codable, Equatable, Sendable {
    let schemaVersion: String
    let response: String
    let profileID: String?
    let profileVersion: String?

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case response
        case profileID = "profileId"
        case profileVersion
    }

    init(
        response: String,
        profileID: String? = nil,
        profileVersion: String? = nil,
        schemaVersion: String = "1"
    ) {
        self.schemaVersion = schemaVersion
        self.response = response
        self.profileID = profileID
        self.profileVersion = profileVersion
    }
}

struct APIMode06TestResult: Codable, Equatable, Sendable {
    let monitorID: String
    let testID: String
    let unitAndScalingID: String
    let name: String?
    let value: Double?
    let minimum: Double?
    let maximum: Double?
    let unit: String?
    let status: Mode06ResultStatus
    let limitation: String?

    private enum CodingKeys: String, CodingKey {
        case monitorID = "monitorId"
        case testID = "testId"
        case unitAndScalingID = "unitAndScalingId"
        case name
        case value
        case minimum
        case maximum
        case unit
        case status
        case limitation
    }
}

struct APIMode06ParseResponse: Codable, Equatable, Sendable {
    let schemaVersion: String
    let catalogVersion: String
    let results: [APIMode06TestResult]

    nonisolated var report: Mode06Report {
        Mode06Report(
            catalogVersion: catalogVersion,
            results: results.map {
                Mode06TestResult(
                    monitorID: $0.monitorID,
                    testID: $0.testID,
                    unitAndScalingID: $0.unitAndScalingID,
                    name: $0.name,
                    value: $0.value,
                    minimum: $0.minimum,
                    maximum: $0.maximum,
                    unit: $0.unit,
                    status: $0.status,
                    limitation: $0.limitation
                )
            }
        )
    }
}
