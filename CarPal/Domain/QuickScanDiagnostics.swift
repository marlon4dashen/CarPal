import Foundation

// Historical scans retain formatted evidence. Accept only known keys and formats,
// never arbitrary provider messages, identifiers, technical summaries or raw frames.
struct QuickScanDiagnostics: Encodable {
    let schema = "quick-scan-1"
    let source: String
    let policy: String?
    let status: String
    let action: String
    let context: String?
    let confidence: String?
    let completeness: Double?
    let findingCount: Int
    let limitationCount: Int
    var limitations = [String]()
    var readings = [String: String]()
    var faultCodes = [String: [String]]()
    var stationaryVerified: Bool?
    var checkEngineLightOn: Bool?
    var confirmedCodeCount: Int?
    var readyMonitors: Int?
    var reportedMonitors: Int?
    var faultSnapshotRecorded: Bool?
    var selfTests = [String: Int]()

    init(_ result: ScanResult) {
        let details = result.quickAssessment
        source = details?.simulated.map { $0 ? "simulated" : "vehicle" } ?? "unknown"
        policy = details?.policyVersion.firstMatch(of: /^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$/).map { String($0.output) }
        status = result.status.rawValue
        action = result.action.rawValue
        context = details?.context.rawValue
        confidence = details?.confidence.rawValue
        completeness = result.completeness.isFinite ? result.completeness : nil
        findingCount = result.findings.count
        limitationCount = result.unavailableData.count
        let categories = ["freeze-frame", "warming up", "engine was off", "self-test", "stationary",
                          "readiness", "operating context", "confirmed", "pending", "permanent", "live signal"]
        limitations = result.unavailableData.map { message in
            categories.first { message.localizedCaseInsensitiveContains($0) } ?? "other"
        }
        guard let details else { return }
        faultSnapshotRecorded = details.evidence.contains { $0.id == "freeze-frame" }
        for item in details.evidence {
            let value = item.detail
            switch item.id {
            case "stationary":
                stationaryVerified = value == "The vehicle reported zero speed at the recorded checks."
            case "readiness":
                if let m = value.wholeMatch(of: /MIL command (on|off)\. Confirmed code count ([0-9]+)\. Ready monitors ([0-9]+) of ([0-9]+) reported\./) {
                    checkEngineLightOn = m.1 == "on"
                    confirmedCodeCount = Int(m.2)
                    readyMonitors = Int(m.3)
                    reportedMonitors = Int(m.4)
                }
            case "codes-confirmed", "codes-pending", "codes-permanent":
                let state = String(item.id.dropFirst(6))
                if value == "None reported." { faultCodes[state] = []; continue }
                let codes = value.components(separatedBy: ", ")
                if codes.allSatisfy({ $0.wholeMatch(of: /[PCBU][0-3][A-F0-9]{3}/) != nil }) {
                    faultCodes[state] = codes
                }
            default:
                if let match = item.id.wholeMatch(of: /signal-[0-9]+-(engineRPM|vehicleSpeed|coolantTemperature|engineLoad|shortTermFuelTrim|longTermFuelTrim|throttlePosition|controlModuleVoltage)/),
                   value.wholeMatch(of: /[-−+]?[0-9][0-9., '’\s]{0,14} (rpm|km\/h|°C|V|%)/) != nil {
                    readings[String(match.1)] = value
                } else if item.id.hasPrefix("test-") {
                    let outcome = value.hasPrefix("Mode 06 · Pass.") ? "pass" :
                        value.hasPrefix("Mode 06 · Outside limits.") ? "outsideLimits" : "uninterpreted"
                    selfTests[outcome, default: 0] += 1
                }
            }
        }
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
