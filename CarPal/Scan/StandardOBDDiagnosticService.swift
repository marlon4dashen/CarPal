import Foundation
import OSLog

actor StandardOBDDiagnosticService: OBDCapabilityDiscovering, OBDSessionInitializing,
    VehicleIdentityReading, TroubleCodeReading, ReadinessReading, FreezeFrameReading,
    LiveDataReading, Mode06Reading, DiagnosticProfileContextConfiguring, QuickScanReading {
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

    func readQuickScan(
        context: QuickScanVehicleContext,
        progress: @escaping @Sendable (QuickScanStage) async -> Void
    ) async throws -> QuickScanEvidence {
        do {
            return try await scheduler.withExclusiveLease(named: "Quick Scan") { session in
                try await self.collectQuickScan(context: context, progress: progress, in: session)
            }
        } catch is OBDTransportError {
            throw QuickScanInterruption.connectionLost
        }
    }

    private func collectQuickScan(
        context: QuickScanVehicleContext,
        progress: @escaping @Sendable (QuickScanStage) async -> Void,
        in session: OBDCommandSession
    ) async throws -> QuickScanEvidence {
        await progress(.checkingVehicle)
        let pids = try await readIfAvailable { try await self.discoverPIDs(in: session) } ?? []
        let baseManifest = try await readIfAvailable {
            try await self.readLiveDataManifest(pids: pids, profileID: nil, profileVersion: nil)
        }
        guard let speedSignal = baseManifest?.signals.first(where: { $0.id == "vehicleSpeed" }),
              let initialSpeed = try await readIfAvailable({
                  try await self.readLiveDataSample(for: speedSignal, in: session)
              }), initialSpeed.value.isFinite, initialSpeed.value >= 0 else {
            return QuickScanEvidence(limitations: ["Vehicle speed was unavailable. CarPal could not verify that the vehicle was parked."])
        }
        guard initialSpeed.value == 0 else { throw QuickScanInterruption.vehicleMoving }

        let profile = try await verifyQuickScanVehicle(context, in: session)
        var limitations = profile.limitations
        let manifest = try await readIfAvailable {
            try await self.readLiveDataManifest(pids: pids, profileID: profile.id, profileVersion: profile.version)
        } ?? baseManifest

        await progress(.checkingTroubleCodes)
        let codes = try await readIfAvailable { try await self.readCodeEvidence(in: session) }
        if let codes {
            limitations.append(contentsOf: DiagnosticCodeState.allCases
                .filter(codes.unreadableStates.contains)
                .map { "The \($0.title.lowercased()) trouble-code response could not be read." })
        }

        await progress(.checkingReadiness)
        let readiness = try await attemptRead { try await self.readReadiness(in: session) }
        if case .unreadable = readiness { limitations.append("The emissions-readiness response could not be read.") }

        await progress(.checkingFreezeFrame)
        let freezeFrame = try await attemptRead { try await self.readFreezeFrame(in: session) }
        if case .unreadable = freezeFrame { limitations.append("The freeze-frame response could not be read.") }

        await progress(.checkingSelfTests)
        let mode06 = try await attemptRead {
            try await self.readMode06(in: session, profileID: profile.id, profileVersion: profile.version)
        }
        if case .unreadable = mode06 { limitations.append("The ECU self-test response could not be read.") }

        await progress(.sampling)
        var signals = [QuickScanSignal]()
        let snapshotSignals = manifest?.signals.filter { Self.snapshotSignalIDs.contains($0.id) } ?? []
        for signal in snapshotSignals where signal.id != speedSignal.id {
            if let sample = try await readIfAvailable({ try await self.readLiveDataSample(for: signal, in: session) }),
               sample.value.isFinite {
                signals.append(Self.snapshotSignal(signal, sample: sample))
            } else {
                limitations.append("Could not read \(signal.name.lowercased()) during the snapshot.")
            }
        }

        let finalSpeed = try await readIfAvailable { try await self.readLiveDataSample(for: speedSignal, in: session) }
        if let finalSpeed, finalSpeed.value.isFinite, finalSpeed.value > 0 {
            throw QuickScanInterruption.vehicleMoving
        }
        let stationary = finalSpeed?.value == 0
        if let finalSpeed, stationary {
            signals.append(Self.snapshotSignal(speedSignal, sample: finalSpeed))
        } else {
            limitations.append("CarPal could not verify vehicle speed at the end of the scan.")
        }

        let supportedIDs = Set(snapshotSignals.map(\.id))
        if !Self.snapshotSignalIDs.isSubset(of: supportedIDs) {
            limitations.append("The vehicle did not advertise every live signal in the Quick Scan snapshot.")
        }
        try Task.checkCancellation()
        return QuickScanEvidence(
            isStationaryVerified: stationary,
            troubleCodes: codes?.report,
            availableCodeStates: codes?.availableStates ?? [],
            readiness: readiness.value,
            freezeFrame: freezeFrame.value,
            mode06: mode06.value,
            signals: signals,
            limitations: limitations
        )
    }

    private func verifyQuickScanVehicle(
        _ context: QuickScanVehicleContext, in session: OBDCommandSession
    ) async throws -> (id: String?, version: String?, limitations: [String]) {
        guard let savedVIN = context.savedVIN, !savedVIN.isEmpty else {
            return (nil, nil, ["This saved vehicle has no VIN for comparison. Profile-specific interpretation was skipped."])
        }

        let mode09 = try await readIfAvailable { try await Self.discoverMode09PIDs(parser: self.parser, in: session) }
        let liveVINs = try await readIfAvailable {
            try await Self.readMode09Strings(
                pid: 0x02, isSupported: mode09?.contains(0x02) == true, parser: self.parser, session: session
            )
        }?.filter(Self.isValidVIN) ?? []
        guard !liveVINs.isEmpty else {
            return (nil, nil, ["The connected vehicle did not provide a VIN for comparison. Profile-specific interpretation was skipped."])
        }
        guard liveVINs.allSatisfy({ $0.uppercased() == savedVIN.uppercased() }) else {
            throw QuickScanInterruption.differentVehicle
        }
        guard let id = context.profileID, let version = context.profileVersion,
              let registry = try? DiagnosticProfileRegistry.bundled.get(),
              registry.containsEnabledProfile(id: id, version: version) else {
            return (nil, nil, [])
        }
        return (id, version, [])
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

    nonisolated private static let snapshotSignalIDs: Set<String> = [
        "engineRPM", "vehicleSpeed", "coolantTemperature", "engineLoad",
        "throttlePosition", "shortTermFuelTrim", "longTermFuelTrim", "controlModuleVoltage"
    ]

    nonisolated private static func snapshotSignal(_ signal: LiveDataSignal, sample: LiveDataSample) -> QuickScanSignal {
        QuickScanSignal(
            id: signal.id, name: signal.name, value: sample.value, unit: signal.unit, precision: signal.precision
        )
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
