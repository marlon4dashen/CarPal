import Foundation
import OSLog

actor StandardOBDDiagnosticService: CapabilityScanning, OBDCapabilityDiscovering, OBDSessionInitializing,
    VehicleIdentityReading, TroubleCodeReading, ReadinessReading, FreezeFrameReading,
    LiveDataReading, Mode06Reading, DiagnosticProfileContextConfiguring {
    nonisolated private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "CarPal",
        category: "OBDService"
    )
    private let scheduler: OBDCommandScheduler
    private let diagnosticParsingClient: any DiagnosticParsingClient
    private let parser = ELM327Parser()
    private let usesScriptedMode06Catalog: Bool
    private var supportedPIDs = Set<UInt8>()
    private var diagnosticProfileID: String?
    private var diagnosticProfileVersion: String?

    init(
        scheduler: OBDCommandScheduler,
        diagnosticParsingClient: any DiagnosticParsingClient = LocalDiagnosticParsingClient(),
        usesScriptedMode06Catalog: Bool = false
    ) {
        self.scheduler = scheduler
        self.diagnosticParsingClient = diagnosticParsingClient
        self.usesScriptedMode06Catalog = usesScriptedMode06Catalog
    }

    func initializeSession() async throws {
        supportedPIDs.removeAll()
        diagnosticProfileID = nil
        diagnosticProfileVersion = nil
        try await scheduler.withExclusiveLease(named: "Initialize vehicle session") { session in
            _ = try await session.execute(
                ELMCommandRequest("ATZ", timeout: .seconds(8), acceptsAnyResponse: true)
            )
            for command in ["ATE0", "ATL0", "ATS0", "ATH0", "ATSP0"] {
                _ = try await session.execute(
                    ELMCommandRequest(command, acceptsAnyResponse: true)
                )
            }
            let identity = try await session.execute(
                ELMCommandRequest("ATI", acceptsAnyResponse: true)
            )
            guard identity.localizedCaseInsensitiveContains("ELM")
                    || identity.localizedCaseInsensitiveContains("OBD") else {
                throw OBDTransportError.invalidResponse(identity)
            }
        }
    }

    func setDiagnosticProfile(id: String?, version: String?) async {
        diagnosticProfileID = id
        diagnosticProfileVersion = version
    }

    func scanCapabilities(simulated: Bool, checkCluster: Bool = false, update: @escaping @Sendable (CapabilityScan) async -> Void) async throws -> CapabilityScan {
        try await scheduler.withExclusiveLease(named: "Vehicle capability scan") { session in
            await CapabilityScan.run(in: session, simulated: simulated, checkCluster: checkCluster, update: update)
        }
    }

    func readGarageSamples() async throws -> [CapabilityScan.Reply]? {
        try await scheduler.withIdleLease(named: "Garage readings") { session in
            var replies = [CapabilityScan.Reply]()
            // These two independent bitmap pages contain the desired readings.
            let pages: [(UInt8, UInt8)] = [(0x20, 0x2F), (0xA0, 0xA6)]
            for (base, pid) in pages {
                let page = try await CapabilityScan.read(base, from: session, timeout: .seconds(1))
                let mask = UInt32(1) << (32 - Int(pid - base))
                guard page.received, page.payloads.contains(where: {
                    UInt32($0, radix: 16).map { $0 & mask != 0 } ?? false
                }) else { continue }
                replies.append(try await CapabilityScan.read(pid, from: session, timeout: .seconds(1)))
            }
            return replies
        }
    }

    // PID 011F is deliberately outside the live-data catalogue: it is sampled
    // only in an already verified parked monitoring session.
    func readEngineRuntimeSeconds() async throws -> Int? {
        guard supportedPIDs.contains(0x1F) else { return nil }
        return try await scheduler.withExclusiveLease(named: "Predeparture runtime") { session in
            let response = try await session.execute(ELMCommandRequest("011F", allowsNoData: true))
            let payloads = self.parser.modePayloads(responseMode: 0x41, pid: 0x1F, in: response)
            guard Set(payloads).count == 1, let bytes = payloads.first, bytes.count == 2 else { return nil }
            return Int(UInt16(bytes[0]) << 8 | UInt16(bytes[1]))
        }
    }

    func discoverSupport() async throws -> OBDSupportReport {
        let discovered = try await scheduler.withExclusiveLease(named: "Discover capabilities") { session in
            try await self.discoverPIDs(in: session)
        }
        supportedPIDs = discovered

        let optional: [(UInt8, String)] = [
            (0x04, "Calculated engine load"), (0x0D, "Vehicle speed"),
            (0x11, "Throttle position"), (0x06, "Short-term fuel trim"),
            (0x07, "Long-term fuel trim")
        ]
        let required: [(UInt8, String)] = [
            (0x0C, "Engine RPM"), (0x05, "Coolant temperature"),
            (0x42, "Control-module voltage"), (0x03, "Fuel-system status")
        ]
        return OBDSupportReport(
            unavailableRequiredReadings: required.compactMap { discovered.contains($0.0) ? nil : $0.1 },
            unavailableOptionalReadings: optional.compactMap { discovered.contains($0.0) ? nil : $0.1 }
        )
    }

    private func discoverPIDs(in session: OBDCommandSession) async throws -> Set<UInt8> {
        var discovered = Set<UInt8>()
        var bases: [UInt8] = [0x00]
        while !bases.isEmpty {
            let base = bases.removeFirst()
            let response = try await session.execute(
                ELMCommandRequest(String(format: "01%02X", base))
            )
            let page = parser.supportedPIDs(base: base, response: response)
            discovered.formUnion(page)
            let nextBase = base + 0x20
            if page.contains(nextBase), nextBase <= 0x40 {
                bases.append(nextBase)
            }
        }
        return discovered
    }

    func readVehicleIdentity() async throws -> OBDVehicleIdentity {
        let parser = parser
        return try await scheduler.withExclusiveLease(named: "Read vehicle identity") { session in
            var supportedModes: [Int] = []
            let protocolDescription = try? await session.execute(
                ELMCommandRequest("ATDP", acceptsAnyResponse: true)
            )

            if let response = try? await Self.executeIdentityRead(
                // The first vehicle request can trigger ELM automatic protocol
                // detection. Give that search time to finish so a timeout does not
                // leave the adapter busy and cause the following 0900 to be STOPPED.
                ELMCommandRequest("0100", timeout: .seconds(15), allowsNoData: true),
                session: session
            ), !Self.isNoData(response), !parser.supportedPIDs(base: 0, response: response).isEmpty {
                supportedModes.append(1)
            }

            let mode09PIDs = try await Self.discoverMode09PIDs(parser: parser, in: session)
            if !mode09PIDs.isEmpty {
                supportedModes.append(9)
            }

            let vin = try await Self.readMode09Strings(
                pid: 0x02,
                isSupported: mode09PIDs.contains(0x02),
                parser: parser,
                session: session
            ).first(where: Self.isValidVIN)
            let calibrationIDs = try await Self.readMode09Strings(
                pid: 0x04,
                isSupported: mode09PIDs.contains(0x04),
                parser: parser,
                session: session
            )
            let ecuNames = try await Self.readMode09Strings(
                pid: 0x0A,
                isSupported: mode09PIDs.contains(0x0A),
                parser: parser,
                session: session
            )

            return OBDVehicleIdentity(
                vin: vin,
                calibrationIDs: calibrationIDs,
                ecuNames: ecuNames,
                supportedModes: supportedModes,
                protocolDescription: protocolDescription
            )
        }
    }

    func readTroubleCodes() async throws -> TroubleCodeReport {
        try await scheduler.withExclusiveLease(named: "Read trouble codes") { session in
            let evidence = try await self.readCodeEvidence(in: session)
            guard evidence.unreadableStates.isEmpty else {
                throw DiagnosticCapabilityError.malformedResponse
            }
            guard !evidence.availableStates.isEmpty else {
                throw DiagnosticCapabilityError.unsupported
            }
            return evidence.report
        }
    }

    private func readCodeEvidence(in session: OBDCommandSession) async throws -> CodeEvidence {
        var responses: [DiagnosticCodeState: String] = [:]
        var unreadableStates: Set<DiagnosticCodeState> = []
        let modes: [(DiagnosticCodeState, String, UInt8)] = [
            (.confirmed, "03", 0x43), (.pending, "07", 0x47), (.permanent, "0A", 0x4A)
        ]
        for (state, command, responseMode) in modes {
            let reading = try await attemptRead {
                try await session.execute(ELMCommandRequest(command, allowsNoData: true))
            }
            if let response = reading.value,
               !Self.isNoData(response) || !parser.modePayloads(responseMode: responseMode, in: response).isEmpty {
                responses[state] = response
            } else if case .unreadable = reading {
                unreadableStates.insert(state)
            }
        }
        guard !responses.isEmpty else {
            return CodeEvidence(report: TroubleCodeReport(), availableStates: [], unreadableStates: unreadableStates)
        }

        let request = APITroubleCodeParseRequest(responses: Self.rawCodes(from: responses))
        do {
            let parsed = try await diagnosticParsingClient.parseTroubleCodes(request)
            return CodeEvidence(
                report: parsed.report, availableStates: Set(responses.keys), unreadableStates: unreadableStates
            )
        } catch DiagnosticCapabilityError.malformedResponse {
            // Validate each group independently when a malformed response would hide other ECU evidence.
            var codes: [DiagnosticCodeState: [DiagnosticTroubleCode]] = [:]
            for state in DiagnosticCodeState.allCases {
                guard let response = responses[state] else { continue }
                let request = APITroubleCodeParseRequest(responses: Self.rawCodes(from: [state: response]))
                let report = try await readIfAvailable {
                    try await self.diagnosticParsingClient.parseTroubleCodes(request).report
                }
                if let report {
                    codes[state] = await report.codes(for: state)
                } else {
                    unreadableStates.insert(state)
                }
            }
            return CodeEvidence(
                report: TroubleCodeReport(
                    confirmed: codes[.confirmed] ?? [], pending: codes[.pending] ?? [], permanent: codes[.permanent] ?? []
                ),
                availableStates: Set(codes.keys),
                unreadableStates: unreadableStates
            )
        }
    }

    nonisolated private static func rawCodes(from responses: [DiagnosticCodeState: String]) -> APIRawTroubleCodeResponses {
        APIRawTroubleCodeResponses(
            confirmed: responses[.confirmed] ?? "NO DATA",
            pending: responses[.pending] ?? "NO DATA",
            permanent: responses[.permanent] ?? "NO DATA"
        )
    }

    func readReadiness() async throws -> ReadinessReport {
        try await scheduler.withExclusiveLease(named: "Read emissions readiness") { session in
            try await self.readReadiness(in: session)
        }
    }

    private func readReadiness(in session: OBDCommandSession) async throws -> ReadinessReport {
        let response = try await session.execute(ELMCommandRequest("0101", allowsNoData: true))
        return try await diagnosticParsingClient.parseReadiness(
            APIReadinessParseRequest(response: response)
        ).report
    }

    func readFreezeFrame() async throws -> FreezeFrameReport {
        try await scheduler.withExclusiveLease(named: "Read freeze frame") { session in
            try await self.readFreezeFrame(in: session)
        }
    }

    private func readFreezeFrame(in session: OBDCommandSession) async throws -> FreezeFrameReport {
        let dtcResponse = try await session.execute(
            ELMCommandRequest("020200", allowsNoData: true)
        )
        guard !Self.isNoData(dtcResponse) else {
            throw DiagnosticCapabilityError.unsupported
        }
        let dtcPayload = parser.payload(for: 0x02, pid: 0x02, in: dtcResponse)
            .flatMap(Self.freezeFrameData)
        let associatedDTC = dtcPayload.flatMap(Self.decodeDTC)
        let definitions: [(UInt8, String, String, Int, @Sendable ([UInt8]) -> Double)] = [
            (0x04, "engineLoad", "Calculated engine load", 1, { Double($0[0]) * 100 / 255 }),
            (0x05, "coolantTemperature", "Coolant temperature", 0, { Double($0[0]) - 40 }),
            (0x0C, "engineRPM", "Engine RPM", 0, { (Double($0[0]) * 256 + Double($0[1])) / 4 }),
            (0x0D, "vehicleSpeed", "Vehicle speed", 0, { Double($0[0]) })
        ]
        var values: [FreezeFrameValue] = []
        for (pid, id, name, precision, transform) in definitions {
            let response = try await session.execute(
                ELMCommandRequest(String(format: "02%02X00", pid), allowsNoData: true)
            )
            guard !Self.isNoData(response),
                  let rawPayload = parser.payload(for: 0x02, pid: pid, in: response),
                  let payload = Self.freezeFrameData(rawPayload),
                  payload.count >= (pid == 0x0C ? 2 : 1) else { continue }
            let unit = switch pid {
            case 0x04: "%"
            case 0x05: "°C"
            case 0x0C: "rpm"
            default: "km/h"
            }
            values.append(
                FreezeFrameValue(
                    id: id, name: name, value: transform(payload),
                    unit: unit, precision: precision
                )
            )
        }
        guard associatedDTC != nil || !values.isEmpty else {
            throw DiagnosticCapabilityError.malformedResponse
        }
        return FreezeFrameReport(associatedDTC: associatedDTC, values: values)
    }

    func readLiveDataManifest() async throws -> LiveDataManifest {
        if supportedPIDs.isEmpty {
            _ = try await discoverSupport()
        }
        return try await readLiveDataManifest(
            pids: supportedPIDs, profileID: diagnosticProfileID, profileVersion: diagnosticProfileVersion
        )
    }

    private func readLiveDataManifest(
        pids: Set<UInt8>, profileID: String?, profileVersion: String?
    ) async throws -> LiveDataManifest {
        try await diagnosticParsingClient.liveDataManifest(
            APILiveDataManifestRequest(
                supportedPIDs: pids.sorted().map { String(format: "%02X", $0) },
                profileID: profileID,
                profileVersion: profileVersion
            )
        ).manifest
    }

    func readLiveDataSample(for signal: LiveDataSignal) async throws -> LiveDataSample {
        try await scheduler.withExclusiveLease(named: "Read live signal") { session in
            try await self.readLiveDataSample(for: signal, in: session)
        }
    }

    private func readLiveDataSample(
        for signal: LiveDataSignal, in session: OBDCommandSession
    ) async throws -> LiveDataSample {
        let expectedByteCount = signal.transform.kind == .unsigned8 ? 1 : 2
        guard signal.mode == 1,
              signal.byteCount == expectedByteCount,
              let pid = UInt8(signal.pid, radix: 16),
              signal.command == String(format: "01%02X", pid) else {
            throw DiagnosticCapabilityError.malformedResponse
        }
        let parser = parser
        let response = try await session.execute(ELMCommandRequest(signal.command, allowsNoData: true))
        let payload: [UInt8]?
        if pid == 0x0D {
            // More than one ECU can report speed. Preserve any positive observation.
            payload = parser.modePayloads(responseMode: 0x41, pid: pid, in: response)
                .filter { !$0.isEmpty }
                .max { $0[0] < $1[0] }
        } else {
            payload = parser.payload(for: 0x01, pid: pid, in: response)
        }
        guard let payload,
              payload.count >= signal.byteCount else {
            throw Self.isNoData(response)
                ? DiagnosticCapabilityError.unsupported : DiagnosticCapabilityError.malformedResponse
        }
        let raw: Double = switch signal.transform.kind {
        case .unsigned8:
            Double(payload[0])
        case .unsigned16BE:
            Double(payload[0]) * 256 + Double(payload[1])
        }
        return LiveDataSample(
            signalID: signal.id,
            value: raw * signal.transform.scale + signal.transform.offset
        )
    }

    func readMode06() async throws -> Mode06Report {
        let profileID = diagnosticProfileID
        let profileVersion = diagnosticProfileVersion
        return try await scheduler.withExclusiveLease(named: "Read ECU self-tests") { session in
            try await self.readMode06(in: session, profileID: profileID, profileVersion: profileVersion)
        }
    }

    private func readMode06(
        in session: OBDCommandSession, profileID: String?, profileVersion: String?
    ) async throws -> Mode06Report {
        let response = try await session.execute(ELMCommandRequest("06", allowsNoData: true))
        return try await diagnosticParsingClient.parseMode06(
            APIMode06ParseRequest(
                response: response,
                profileID: usesScriptedMode06Catalog ? "simulator-mode06" : profileID,
                profileVersion: profileVersion
            )
        ).report
    }

    private func readIfAvailable<Value>(_ read: () async throws -> Value) async throws -> Value? {
        try await attemptRead(read).value
    }

    private func attemptRead<Value>(_ read: () async throws -> Value) async throws -> CollectionRead<Value> {
        do {
            try Task.checkCancellation()
            let value = try await read()
            try Task.checkCancellation()
            return .available(value)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as OBDTransportError {
            switch error {
            case .bluetoothUnavailable, .adapterNotFound, .connectionFailed, .serialChannelUnavailable, .notificationsUnavailable:
                throw error
            case .commandTimedOut, .invalidResponse, .adapterRejectedCommand:
                return .unreadable
            }
        } catch DiagnosticCapabilityError.unsupported {
            return .unsupported
        } catch DiagnosticCapabilityError.malformedResponse {
            return .unreadable
        } catch is LocalDiagnosticCatalogError {
            return .unreadable
        }
    }

    nonisolated private static func discoverMode09PIDs(
        parser: ELM327Parser, in session: OBDCommandSession
    ) async throws -> Set<UInt8> {
        let response = try await executeIdentityRead(
            ELMCommandRequest("0900", allowsNoData: true), session: session
        )
        return isNoData(response) ? [] : parser.supportedPIDs(base: 0, requestMode: 0x09, response: response)
    }

    nonisolated private static func readMode09Strings(
        pid: UInt8,
        isSupported: Bool,
        parser: ELM327Parser,
        session: OBDCommandSession
    ) async throws -> [String] {
        guard isSupported else { return [] }
        let response = try await executeIdentityRead(
            ELMCommandRequest(String(format: "09%02X", pid), allowsNoData: true),
            session: session
        )
        guard !isNoData(response) else { return [] }
        return parser.vehicleInformationStrings(pid: pid, response: response)
    }

    nonisolated private static func isValidVIN(_ value: String) -> Bool {
        value.count == 17
            && value.allSatisfy { character in
                character.isASCII
                    && (character.isNumber || character.isLetter)
                    && !["I", "O", "Q"].contains(character.uppercased())
            }
    }

    nonisolated private static func executeIdentityRead(
        _ request: ELMCommandRequest,
        session: OBDCommandSession
    ) async throws -> String {
        do {
            return try await session.execute(request)
        } catch let error as OBDTransportError {
            guard case let .adapterRejectedCommand(command, response) = error,
                  response.caseInsensitiveCompare("STOPPED") == .orderedSame else {
                throw error
            }
            logger.notice(
                "Retrying interrupted read-only identity command=\(command, privacy: .public) attempt=2"
            )
            try await Task.sleep(for: .milliseconds(350))
            return try await session.execute(request)
        }
    }

    nonisolated private static func isNoData(_ response: String) -> Bool {
        response.localizedCaseInsensitiveContains("NO DATA")
    }

    nonisolated private static func decodeDTC(_ payload: [UInt8]) -> String? {
        guard payload.count >= 2 else { return nil }
        let high = payload[0]
        let low = payload[1]
        guard high != 0 || low != 0 else { return nil }
        let family = ["P", "C", "B", "U"][Int(high >> 6)]
        let value = (UInt16(high & 0x3F) << 8) | UInt16(low)
        return String(format: "%@%04X", family, value)
    }

    nonisolated private static func freezeFrameData(_ payload: [UInt8]) -> [UInt8]? {
        guard payload.first == 0 else { return nil }
        return Array(payload.dropFirst())
    }
}

private struct CodeEvidence: Sendable {
    let report: TroubleCodeReport
    let availableStates: Set<DiagnosticCodeState>
    let unreadableStates: Set<DiagnosticCodeState>
}

nonisolated private enum CollectionRead<Value> {
    case available(Value)
    case unsupported
    case unreadable

    var value: Value? {
        if case let .available(value) = self { return value }
        return nil
    }
}

extension StandardOBDDiagnosticService: TripFuelReading {
    func readFuelPID(_ pid: UInt8) async throws -> CapabilityScan.Reply {
        try await scheduler.withExclusiveLease(named: "Trip fuel reading") { session in
            try await CapabilityScan.read(pid, from: session)
        }
    }

    func fuelPlan(profileGasoline: Bool, direct: Bool) async throws -> TripFuelPlan {
        var plan = TripFuelPlan(tank: supportedPIDs.contains(0x2F), profileGasoline: profileGasoline)
        if supportedPIDs.contains(0x51) {
            let reply = try await readFuelPID(0x51)
            if reply.received, let first = reply.payloads.first {
                if Set(reply.payloads).count == 1 {
                    plan.type = UInt8(first, radix: 16)
                    if plan.type == 0 { plan.type = nil }
                } else {
                    plan.profileGasoline = false
                }
            }
        }
        // Generic manifest discovery ends at 0140. Check the dedicated support page
        // once per verified connection without changing the shared catalogue.
        if !direct, plan.gasoline, supportedPIDs.contains(0x60) {
            let page = try await readFuelPID(0x80)
            plan.flow = page.received && page.payloads.contains { hex in
                guard let bits = UInt32(hex, radix: 16) else { return false }
                return bits & 0x08 != 0
            }
        }
        return plan
    }
}
