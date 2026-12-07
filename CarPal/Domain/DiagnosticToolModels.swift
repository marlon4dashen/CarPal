import Foundation

enum DiagnosticCapabilityError: Error, Equatable, Sendable {
    case unsupported
    case malformedResponse
}

nonisolated enum DiagnosticCodeState: String, CaseIterable, Codable, Identifiable, Sendable {
    case confirmed
    case pending
    case permanent

    var id: Self { self }

    var title: String {
        switch self {
        case .confirmed: "Confirmed"
        case .pending: "Pending"
        case .permanent: "Permanent"
        }
    }
}

struct TroubleCodeReport: Equatable, Sendable {
    let confirmed: [DiagnosticTroubleCode]
    let pending: [DiagnosticTroubleCode]
    let permanent: [DiagnosticTroubleCode]

    nonisolated init(
        confirmed: [DiagnosticTroubleCode] = [],
        pending: [DiagnosticTroubleCode] = [],
        permanent: [DiagnosticTroubleCode] = []
    ) {
        self.confirmed = confirmed
        self.pending = pending
        self.permanent = permanent
    }

    var totalCount: Int { confirmed.count + pending.count + permanent.count }

    func codes(for state: DiagnosticCodeState) -> [DiagnosticTroubleCode] {
        switch state {
        case .confirmed: confirmed
        case .pending: pending
        case .permanent: permanent
        }
    }
}

enum ReadinessIgnitionType: String, Equatable, Sendable {
    case spark = "Spark ignition"
    case compression = "Compression ignition"
}

struct ReadinessMonitor: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let isComplete: Bool

    nonisolated init(id: String, name: String, isComplete: Bool) {
        self.id = id
        self.name = name
        self.isComplete = isComplete
    }
}

struct ReadinessReport: Equatable, Sendable {
    let isMILOn: Bool
    let confirmedDTCCount: Int
    let ignitionType: ReadinessIgnitionType
    let monitors: [ReadinessMonitor]

    nonisolated init(
        isMILOn: Bool,
        confirmedDTCCount: Int,
        ignitionType: ReadinessIgnitionType,
        monitors: [ReadinessMonitor]
    ) {
        self.isMILOn = isMILOn
        self.confirmedDTCCount = confirmedDTCCount
        self.ignitionType = ignitionType
        self.monitors = monitors
    }

    var completedMonitorCount: Int { monitors.count(where: \.isComplete) }
    var incompleteMonitorCount: Int { monitors.count - completedMonitorCount }
}

struct FreezeFrameValue: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let value: Double
    let unit: String
    let precision: Int

    nonisolated init(id: String, name: String, value: Double, unit: String, precision: Int) {
        self.id = id
        self.name = name
        self.value = value
        self.unit = unit
        self.precision = precision
    }
}

struct FreezeFrameReport: Equatable, Sendable {
    let associatedDTC: String?
    let values: [FreezeFrameValue]

    nonisolated init(associatedDTC: String?, values: [FreezeFrameValue]) {
        self.associatedDTC = associatedDTC
        self.values = values
    }
}

enum LiveDataTransformKind: String, Codable, Equatable, Sendable {
    case unsigned8 = "unsigned_8"
    case unsigned16BE = "unsigned_16_be"
}

struct LiveDataTransform: Codable, Equatable, Sendable {
    let kind: LiveDataTransformKind
    let scale: Double
    let offset: Double

    nonisolated init(kind: LiveDataTransformKind, scale: Double, offset: Double) {
        self.kind = kind
        self.scale = scale
        self.offset = offset
    }
}

struct LiveDataSignal: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let mode: Int
    let pid: String
    let command: String
    let responseMode: String
    let name: String
    let unit: String
    let byteCount: Int
    let transform: LiveDataTransform
    let precision: Int
    let pollIntervalMs: Int

    nonisolated init(
        id: String, mode: Int, pid: String, command: String, responseMode: String,
        name: String, unit: String, byteCount: Int, transform: LiveDataTransform,
        precision: Int, pollIntervalMs: Int
    ) {
        self.id = id
        self.mode = mode
        self.pid = pid
        self.command = command
        self.responseMode = responseMode
        self.name = name
        self.unit = unit
        self.byteCount = byteCount
        self.transform = transform
        self.precision = precision
        self.pollIntervalMs = pollIntervalMs
    }
}

struct LiveDataManifest: Equatable, Sendable {
    let id: String
    let catalogVersion: String
    let signals: [LiveDataSignal]
    let limitations: [String]

    nonisolated init(
        id: String, catalogVersion: String, signals: [LiveDataSignal], limitations: [String]
    ) {
        self.id = id
        self.catalogVersion = catalogVersion
        self.signals = signals
        self.limitations = limitations
    }
}

struct LiveDataSample: Identifiable, Equatable, Sendable {
    let id: UUID
    let signalID: String
    let recordedAt: Date
    let value: Double

    nonisolated init(
        id: UUID = UUID(),
        signalID: String,
        recordedAt: Date = .now,
        value: Double
    ) {
        self.id = id
        self.signalID = signalID
        self.recordedAt = recordedAt
        self.value = value
    }
}

enum Mode06ResultStatus: String, Codable, Equatable, Sendable {
    case pass
    case fail
    case uninterpreted
}

struct Mode06TestResult: Identifiable, Equatable, Sendable {
    var id: String { "\(monitorID)-\(testID)-\(unitAndScalingID)" }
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

    nonisolated init(
        monitorID: String, testID: String, unitAndScalingID: String, name: String?, value: Double?,
        minimum: Double?, maximum: Double?, unit: String?, status: Mode06ResultStatus,
        limitation: String?
    ) {
        self.monitorID = monitorID
        self.testID = testID
        self.unitAndScalingID = unitAndScalingID
        self.name = name
        self.value = value
        self.minimum = minimum
        self.maximum = maximum
        self.unit = unit
        self.status = status
        self.limitation = limitation
    }
}

struct Mode06Report: Equatable, Sendable {
    let catalogVersion: String
    let results: [Mode06TestResult]

    nonisolated init(catalogVersion: String, results: [Mode06TestResult]) {
        self.catalogVersion = catalogVersion
        self.results = results
    }
}

enum DiagnosticToolFailure: Error, Equatable, Sendable {
    case adapterUnavailable
    case connectionLost
    case timedOut
    case unsupported
    case invalidVehicleResponse
    case catalogUnavailable
    case cancelled
    case unknown

    var title: String {
        switch self {
        case .adapterUnavailable: "Adapter unavailable"
        case .connectionLost: "Connection lost"
        case .timedOut: "Vehicle response timed out"
        case .unsupported: "Tool unavailable"
        case .invalidVehicleResponse: "Response could not be read"
        case .catalogUnavailable: "Diagnostic catalog unavailable"
        case .cancelled: "Reading cancelled"
        case .unknown: "Reading failed"
        }
    }

    var guidance: String {
        switch self {
        case .adapterUnavailable:
            "Connect and initialize the supported adapter, then try again."
        case .connectionLost:
            "Keep the phone near the adapter and confirm the ignition is on."
        case .timedOut:
            "Leave the adapter connected and retry the reading."
        case .unsupported:
            "This vehicle did not report the standard data required by this tool."
        case .invalidVehicleResponse:
            "The adapter returned data CarPal could not safely interpret. Retry once before checking the connection."
        case .catalogUnavailable:
            "CarPal could not read the diagnostic data bundled with the app."
        case .cancelled:
            "No diagnostic result was saved."
        case .unknown:
            "Check the adapter connection and try again."
        }
    }
}
