import CryptoKit
import Foundation

actor LocalDiagnosticParsingClient: DiagnosticParsingClient {
    private let parser = ELM327Parser()
    private let bundle: Bundle
    private lazy var dtcCatalog = Result {
        try LocalDiagnosticCatalog<DTCCatalogEntry>.load("dtc_catalog", from: bundle)
    }
    private lazy var liveDataCatalog = Result {
        try LocalDiagnosticCatalog<LiveDataCatalogEntry>.load("live_data_catalog", from: bundle)
    }
    private lazy var mode06Catalog = Result {
        try LocalDiagnosticCatalog<Mode06CatalogEntry>.load("mode06_catalog", from: bundle)
    }

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func parseTroubleCodes(_ request: APITroubleCodeParseRequest) throws -> APITroubleCodeParseResponse {
        let catalog = try dtcCatalog.get()
        guard let fallbackSummary = catalog.fallbackSummary, !fallbackSummary.isEmpty else {
            throw LocalDiagnosticCatalogError.unavailable
        }

        let responses: [(DiagnosticCodeState, UInt8, String)] = [
            (.confirmed, 0x43, request.responses.confirmed),
            (.pending, 0x47, request.responses.pending),
            (.permanent, 0x4A, request.responses.permanent)
        ]
        var codes: [APIParsedDiagnosticCode] = []
        for (state, mode, response) in responses {
            let payloads = parser.modePayloads(responseMode: mode, in: response)
            if payloads.isEmpty && isNoData(response) { continue }
            guard !payloads.isEmpty else { throw DiagnosticCapabilityError.malformedResponse }

            var seen: Set<String> = []
            for payload in payloads {
                guard !payload.isEmpty,
                      payload.count.isMultiple(of: 2) || payload.last == 0 else {
                    throw DiagnosticCapabilityError.malformedResponse
                }
                for index in stride(from: 0, to: max(0, payload.count - 1), by: 2) {
                    let high = payload[index]
                    let low = payload[index + 1]
                    guard high != 0 || low != 0 else { break }
                    let family = ["P", "C", "B", "U"][Int(high >> 6)]
                    let value = (UInt16(high & 0x3F) << 8) | UInt16(low)
                    let code = String(format: "%@%04X", family, value)
                    guard seen.insert(code).inserted else { continue }
                    let summary = catalog.entries.first { $0.code == code }?.summary ?? fallbackSummary
                    codes.append(APIParsedDiagnosticCode(code: code, summary: summary, state: state))
                }
            }
        }
        return APITroubleCodeParseResponse(
            schemaVersion: "1", catalogVersion: catalog.catalogVersion, codes: codes
        )
    }

    func parseReadiness(_ request: APIReadinessParseRequest) throws -> APIReadinessParseResponse {
        guard let bytes = parser.payload(for: 0x01, pid: 0x01, in: request.response) else {
            throw isNoData(request.response)
                ? DiagnosticCapabilityError.unsupported : DiagnosticCapabilityError.malformedResponse
        }
        guard bytes.count >= 4 else { throw DiagnosticCapabilityError.malformedResponse }

        let common = bytes[1]
        let isSparkIgnition = common & 0x08 == 0
        let continuous: [(id: String, name: String, availability: UInt8, incomplete: UInt8)] = [
            ("misfire", "Misfire", 0x80, 0x04),
            ("fuelSystem", "Fuel system", 0x40, 0x02),
            ("components", "Comprehensive components", 0x20, 0x01)
        ]
        let spark: [(id: String, name: String, mask: UInt8)] = [
            ("catalyst", "Catalyst", 0x80),
            ("heatedCatalyst", "Heated catalyst", 0x40),
            ("evaporativeSystem", "Evaporative system", 0x20),
            ("secondaryAir", "Secondary air system", 0x10),
            ("airConditioning", "A/C refrigerant", 0x08),
            ("oxygenSensor", "Oxygen sensor", 0x04),
            ("oxygenSensorHeater", "Oxygen sensor heater", 0x02),
            ("egrSystem", "EGR system", 0x01)
        ]
        let compression: [(id: String, name: String, mask: UInt8)] = [
            ("nmhcCatalyst", "NMHC catalyst", 0x80),
            ("noxScr", "NOx/SCR system", 0x40),
            ("boostPressure", "Boost pressure", 0x10),
            ("exhaustGasSensor", "Exhaust gas sensor", 0x04),
            ("particulateMatterFilter", "Particulate matter filter", 0x02),
            ("egrVvtSystem", "EGR/VVT system", 0x01)
        ]
        let commonMonitors = continuous.filter { common & $0.availability != 0 }.map {
            APIReadinessMonitor(id: $0.id, name: $0.name, isComplete: common & $0.incomplete == 0)
        }
        let specificMonitors = (isSparkIgnition ? spark : compression).filter { bytes[2] & $0.mask != 0 }.map {
            APIReadinessMonitor(id: $0.id, name: $0.name, isComplete: bytes[3] & $0.mask == 0)
        }
        return APIReadinessParseResponse(
            schemaVersion: "1", isMILOn: bytes[0] & 0x80 != 0,
            confirmedDTCCount: Int(bytes[0] & 0x7F),
            ignitionType: isSparkIgnition ? .spark : .compression,
            monitors: commonMonitors + specificMonitors
        )
    }

    func liveDataManifest(_ request: APILiveDataManifestRequest) throws -> APILiveDataManifestResponse {
        let catalog = try liveDataCatalog.get()
        guard catalog.entries.allSatisfy(\.isValid),
              Set(catalog.entries.map(\.id)).count == catalog.entries.count else {
            throw LocalDiagnosticCatalogError.unavailable
        }
        let pids = Set(request.supportedPIDs.map { $0.uppercased() })
        let transforms = Set(request.supportedTransforms)
        let signals = catalog.entries.filter { entry in
            pids.contains(entry.pid)
                && transforms.contains(entry.transform.kind)
                && (entry.profileIds.isEmpty || request.profileID.map(entry.profileIds.contains) == true)
        }.map(\.signal)

        let identity: [String: Any] = [
            "catalog": catalog.catalogVersion,
            "profile_id": request.profileID.map { $0 as Any } ?? NSNull(),
            "profile_version": request.profileVersion.map { $0 as Any } ?? NSNull(),
            "signals": signals.map(\.id)
        ]
        let data = try JSONSerialization.data(withJSONObject: identity, options: [.sortedKeys, .withoutEscapingSlashes])
        let manifestID = SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
        let limitations = signals.isEmpty
            ? ["No vehicle-reported PIDs matched the active catalog and client decoder."] : []
        return APILiveDataManifestResponse(
            schemaVersion: "1", manifestID: manifestID, catalogVersion: catalog.catalogVersion,
            profileID: request.profileID, profileVersion: request.profileVersion,
            signals: signals, limitations: limitations
        )
    }

    func parseMode06(_ request: APIMode06ParseRequest) throws -> APIMode06ParseResponse {
        let records = parser.modePayloads(responseMode: 0x46, in: request.response)
        guard !records.isEmpty else {
            throw isNoData(request.response)
                ? DiagnosticCapabilityError.unsupported : DiagnosticCapabilityError.malformedResponse
        }

        let catalog = try mode06Catalog.get()
        let results = try records.map { record in
            try mode06Result(record, profileID: request.profileID, entries: catalog.entries)
        }
        return APIMode06ParseResponse(
            schemaVersion: "1", catalogVersion: catalog.catalogVersion, results: results
        )
    }

    private func mode06Result(
        _ record: [UInt8], profileID: String?, entries: [Mode06CatalogEntry]
    ) throws -> APIMode06TestResult {
        guard record.count >= 9 else { throw DiagnosticCapabilityError.malformedResponse }
        let ids = (
            monitor: String(format: "%02X", record[0]),
            test: String(format: "%02X", record[1]),
            scaling: String(format: "%02X", record[2])
        )
        let matches = entries.filter { $0.matches(profileID, ids: ids) }
        guard matches.count == 1, let definition = matches.first,
              definition.scale.isFinite, definition.scale > 0, definition.offset.isFinite else {
            return APIMode06TestResult(
                monitorID: ids.monitor, testID: ids.test, unitAndScalingID: ids.scaling,
                name: nil, value: nil, minimum: nil, maximum: nil, unit: nil, status: .uninterpreted,
                limitation: "No matching test definition exists for the active vehicle profile."
            )
        }

        let rawValue = UInt16(record[3]) * 256 + UInt16(record[4])
        let rawMinimum = UInt16(record[5]) * 256 + UInt16(record[6])
        let rawMaximum = UInt16(record[7]) * 256 + UInt16(record[8])
        guard rawMinimum <= rawMaximum else { throw DiagnosticCapabilityError.malformedResponse }
        let value = Double(rawValue) * definition.scale + definition.offset
        let minimum = Double(rawMinimum) * definition.scale + definition.offset
        let maximum = Double(rawMaximum) * definition.scale + definition.offset
        guard value.isFinite, minimum.isFinite, maximum.isFinite else {
            throw LocalDiagnosticCatalogError.unavailable
        }
        return APIMode06TestResult(
            monitorID: ids.monitor, testID: ids.test, unitAndScalingID: ids.scaling,
            name: definition.name, value: value, minimum: minimum, maximum: maximum,
            unit: definition.unit, status: (minimum...maximum).contains(value) ? .pass : .fail,
            limitation: nil
        )
    }

    private func isNoData(_ response: String) -> Bool {
        response.localizedCaseInsensitiveContains("NO DATA")
    }
}
