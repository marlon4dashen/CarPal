import Foundation
import Testing
@testable import CarPal

@MainActor
struct OBDArchitectureTests {
    @Test
    func adapterSessionManagerPublishesTransportState() async throws {
        let adapter = ScriptedMockAdapter(scenario: .healthy, delay: .zero)
        let manager = AdapterSessionManager(client: adapter, initializer: adapter)

        #expect(manager.connectionState == .notChecked)

        let discovered = try await manager.prepareConnection()

        #expect(discovered.name == "Veepeak OBDCheck BLE")
        #expect(manager.connectionState == .vehicleReady(name: "Veepeak OBDCheck BLE"))

        manager.disconnect()
        #expect(manager.connectionState == .disconnected)
    }

    @Test
    func commandSchedulerPreventsConcurrentELMCommands() async throws {
        let executor = RecordingELMExecutor(delay: .milliseconds(20))
        let scheduler = OBDCommandScheduler(executor: executor)

        async let first = scheduler.execute(ELMCommandRequest("010C"))
        async let second = scheduler.execute(ELMCommandRequest("010D"))
        _ = try await (first, second)

        #expect(executor.maximumConcurrentCommands == 1)
        #expect(Set(executor.commands) == ["010C", "010D"])
    }

    @Test
    func diagnosticServiceInitializesELMInsideOneOrderedOperation() async throws {
        let executor = RecordingELMExecutor(responses: ["ATI": "ELM327 v1.5"])
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: diagnosticClient()
        )

        try await service.initializeSession()

        #expect(executor.commands == [
            "ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI"
        ])
    }

    @Test
    func diagnosticServiceReadsMode09VehicleIdentity() async throws {
        let executor = RecordingELMExecutor(responses: [
            "ATDP": "AUTO, ISO 15765-4 (CAN 11/500)",
            "0100": "41 00 18 18 00 01",
            "0900": "49 00 50 40 00 00",
            "0902": "0: 49 02 01 4A 54 4A 59 41 52\n1: 42 5A 30 4C 32 30 30 30\n2: 30 30 31",
            "0904": "49 04 01 43 41 4C 2D 54 45 53 54",
            "090A": "49 0A 01 45 43 4D"
        ])
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: diagnosticClient()
        )

        let identity = try await service.readVehicleIdentity()

        #expect(identity.vin == "JTJYARBZ0L2000001")
        #expect(identity.calibrationIDs == ["CAL-TEST"])
        #expect(identity.ecuNames == ["ECM"])
        #expect(identity.supportedModes == [1, 9])
        #expect(identity.protocolDescription == "AUTO, ISO 15765-4 (CAN 11/500)")
        #expect(
            executor.requests.first(where: { $0.command == "0100" })?.timeout
                == .seconds(15)
        )
    }

    @Test
    func vehicleIdentityRetriesStoppedMode09SupportReadOnce() async throws {
        let executor = InterruptedIdentityExecutor()
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: diagnosticClient()
        )

        let identity = try await service.readVehicleIdentity()

        #expect(identity.vin == "JTJYARBZ0L2000001")
        #expect(executor.commands == ["ATDP", "0100", "0900", "0900", "0902"])
    }

    @Test
    func standaloneTroubleCodeCapabilityReadsAllEvidenceStatesUnderOneLease() async throws {
        let executor = RecordingELMExecutor(responses: [
            "03": "43 01 71",
            "07": "47 03 00",
            "0A": "4A 04 20"
        ])
        let backend = diagnosticClient(codes: [
            APIParsedDiagnosticCode(code: "P0171", summary: "Lean", state: .confirmed),
            APIParsedDiagnosticCode(code: "P0300", summary: "Misfire", state: .pending),
            APIParsedDiagnosticCode(code: "P0420", summary: "Catalyst", state: .permanent)
        ])
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: backend
        )

        let report = try await service.readTroubleCodes()

        #expect(report.confirmed.map(\.code) == ["P0171"])
        #expect(report.pending.map(\.code) == ["P0300"])
        #expect(report.permanent.map(\.code) == ["P0420"])
        #expect(executor.commands == ["03", "07", "0A"])
        #expect(await backend.troubleCodeRequests.first?.responses.pending == "47 03 00")
    }

    @Test
    func standaloneReadinessCapabilityDecodesMode01PID01() async throws {
        let executor = RecordingELMExecutor(responses: [
            "0101": "41 01 00 E0 84 00"
        ])
        let backend = diagnosticClient(
            readiness: APIReadinessParseResponse(
                schemaVersion: "1",
                isMILOn: false,
                confirmedDTCCount: 0,
                ignitionType: .spark,
                monitors: [
                    APIReadinessMonitor(id: "misfire", name: "Misfire", isComplete: true),
                    APIReadinessMonitor(id: "fuelSystem", name: "Fuel system", isComplete: true),
                    APIReadinessMonitor(id: "components", name: "Components", isComplete: true),
                    APIReadinessMonitor(id: "catalyst", name: "Catalyst", isComplete: true),
                    APIReadinessMonitor(id: "oxygenSensor", name: "Oxygen sensor", isComplete: true)
                ]
            )
        )
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: backend
        )

        let report = try await service.readReadiness()

        #expect(!report.isMILOn)
        #expect(report.confirmedDTCCount == 0)
        #expect(report.monitors.count == 5)
        #expect(report.incompleteMonitorCount == 0)
        #expect(await backend.readinessRequests.first?.response == "41 01 00 E0 84 00")
    }

    @Test
    func freezeFrameIsRetrievedAndDecodedLocallyWithoutBackendParsing() async throws {
        let executor = RecordingELMExecutor(responses: [
            "020200": "42 02 00 01 71",
            "020400": "42 04 00 80",
            "020500": "42 05 00 78",
            "020C00": "42 0C 00 1C C8",
            "020D00": "42 0D 00 3E"
        ])
        let backend = diagnosticClient()
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: backend
        )

        let report = try await service.readFreezeFrame()

        #expect(report.associatedDTC == "P0171")
        #expect(report.values.first { $0.id == "engineRPM" }?.value == 1_842)
        #expect(executor.commands == ["020200", "020400", "020500", "020C00", "020D00"])
        #expect(await backend.troubleCodeRequests.isEmpty)
    }

    @Test
    func liveDataUsesBackendManifestThenDecodesSamplesOnDevice() async throws {
        let executor = RecordingELMExecutor(responses: [
            "0100": "41 00 00 10 00 00",
            "010C": "41 0C 0B B8"
        ])
        let signal = LiveDataSignal(
            id: "engineRPM", mode: 1, pid: "0C", command: "010C", responseMode: "41",
            name: "Engine RPM", unit: "rpm", byteCount: 2,
            transform: LiveDataTransform(kind: .unsigned16BE, scale: 0.25, offset: 0),
            precision: 0, pollIntervalMs: 250
        )
        let backend = diagnosticClient(
            liveData: APILiveDataManifestResponse(
                schemaVersion: "1", manifestID: "1234567890abcdef", catalogVersion: "1.0.0",
                profileID: nil, profileVersion: nil, signals: [signal], limitations: []
            )
        )
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: backend
        )
        await service.setDiagnosticProfile(id: "lexus-nx300-2020-na", version: "1.0.0")

        let manifest = try await service.readLiveDataManifest()
        let sample = try await service.readLiveDataSample(for: try #require(manifest.signals.first))

        #expect(sample.value == 750)
        #expect(await backend.liveDataManifestRequests.first?.supportedPIDs.contains("0C") == true)
        #expect(await backend.liveDataManifestRequests.first?.profileID == "lexus-nx300-2020-na")
        #expect(executor.commands == ["0100", "010C"])
    }

    @Test
    func mode06ForwardsRawVehicleEvidenceToBackend() async throws {
        let executor = RecordingELMExecutor(responses: ["06": "46 A2 0B 7F 00 18 00 0A 00 32"])
        let backend = diagnosticClient(
            mode06: APIMode06ParseResponse(
                schemaVersion: "1", catalogVersion: "1.0.0",
                results: [
                    APIMode06TestResult(
                        monitorID: "A2", testID: "0B", unitAndScalingID: "7F", name: nil, value: nil,
                        minimum: nil, maximum: nil, unit: nil, status: .uninterpreted,
                        limitation: "Unknown"
                    )
                ]
            )
        )
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: executor),
            diagnosticParsingClient: backend
        )
        await service.setDiagnosticProfile(id: "lexus-nx300-2020-na", version: "1.0.0")

        let report = try await service.readMode06()

        #expect(report.results.first?.status == .uninterpreted)
        #expect(await backend.mode06Requests.first?.response == "46 A2 0B 7F 00 18 00 0A 00 32")
        #expect(await backend.mode06Requests.first?.profileID == "lexus-nx300-2020-na")
    }

    @Test
    func standardServiceReadsAllToolsThroughBundledDiagnostics() async throws {
        let executor = RecordingELMExecutor(responses: [
            "0100": "41 00 00 10 00 00",
            "0101": "41 01 81 E0 A5 20",
            "010C": "41 0C 0B B8",
            "03": "43 01 71 00 00",
            "07": "NO DATA",
            "0A": "NO DATA",
            "020200": "42 02 00 01 71",
            "020400": "42 04 00 80",
            "020500": "42 05 00 78",
            "020C00": "42 0C 00 1C C8",
            "020D00": "42 0D 00 3E",
            "06": "46 A2 0B 7F 00 18 00 0A 00 32"
        ])
        let diagnostics = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: executor))

        let codes = try await diagnostics.readTroubleCodes()
        let readiness = try await diagnostics.readReadiness()
        let freezeFrame = try await diagnostics.readFreezeFrame()
        let manifest = try await diagnostics.readLiveDataManifest()
        let sample = try await diagnostics.readLiveDataSample(for: try #require(manifest.signals.first))
        let selfTests = try await diagnostics.readMode06()

        #expect(codes.confirmed.first?.summary == "System too lean (bank 1)")
        #expect(readiness.isMILOn)
        #expect(freezeFrame.associatedDTC == "P0171")
        #expect(manifest.signals.map(\.id) == ["engineRPM"])
        #expect(sample.value == 750)
        #expect(selfTests.results.first?.status == .uninterpreted)
        #expect(executor.maximumConcurrentCommands == 1)
    }

    @Test
    func quickScanReusesRawToolReadsUnderOneLease() async throws {
        let executor = RecordingELMExecutor(responses: Self.quickScanResponses, delay: .milliseconds(2))
        let scheduler = OBDCommandScheduler(executor: executor)
        let service = StandardOBDDiagnosticService(scheduler: scheduler)
        let (stages, progress) = AsyncStream<QuickScanStage>.makeStream()
        let scan = Task {
            defer { progress.finish() }
            return try await service.readQuickScan(context: Self.scanContext) { stage in
                progress.yield(stage)
            }
        }
        for await stage in stages where stage == .checkingTroubleCodes { break }
        async let standalone = service.readReadiness()

        let evidence = try await scan.value
        let readiness = try await standalone

        #expect(evidence.isStationaryVerified)
        #expect(evidence.availableCodeStates == [.confirmed, .pending, .permanent])
        #expect(evidence.troubleCodes?.confirmed.map(\.code) == ["P0171"])
        #expect(evidence.readiness == readiness)
        #expect(evidence.freezeFrame?.associatedDTC == "P0171")
        #expect(evidence.mode06?.results.first?.status == .uninterpreted)
        #expect(evidence.signals.first { $0.id == "engineRPM" }?.value == 750)
        #expect(executor.commands.prefix(4) == ["0100", "010D", "0900", "0902"])
        #expect(executor.commands.suffix(2) == ["010D", "0101"])
        #expect(executor.commands.filter { $0 == "0101" }.count == 2)
        #expect(executor.maximumConcurrentCommands == 1)
        #expect(await scheduler.activeOperationName == nil)
    }

    @Test
    func quickScanPreservesConfirmedCodeWhenOptionalStatesAreMissingOrMalformed() async throws {
        var responses = Self.quickScanResponses
        responses["03"] = "43 01 71\nNO DATA"
        responses["07"] = "47 03"
        responses["0A"] = "NO DATA"
        let executor = RecordingELMExecutor(responses: responses)
        let service = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: executor))

        let evidence = try await service.readQuickScan(context: Self.scanContext) { _ in }

        #expect(evidence.troubleCodes?.confirmed.map(\.code) == ["P0171"])
        #expect(evidence.availableCodeStates == [.confirmed])
        #expect(evidence.limitations.contains("The pending trouble-code response could not be read."))
        #expect(evidence.limitations.contains("The permanent trouble-code response could not be read.") == false)
        await #expect(throws: DiagnosticCapabilityError.malformedResponse) {
            try await service.readTroubleCodes()
        }
    }

    @Test(arguments: [["41 0D 01"], ["41 0D 00\n41 0D 03"], ["41 0D 00", "41 0D 05"]])
    func quickScanRejectsMotionAtEitherStationaryCheck(speedResponses: [String]) async throws {
        let executor = RecordingELMExecutor(
            responses: Self.quickScanResponses, speedResponses: speedResponses
        )
        let service = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: executor))

        await #expect(throws: QuickScanInterruption.vehicleMoving) {
            try await service.readQuickScan(context: Self.scanContext) { _ in }
        }
        #expect(executor.commands.filter { $0 == "010D" }.count == speedResponses.count)
        if speedResponses.count == 1 {
            #expect(executor.commands == ["0100", "010D"])
        }
    }

    @Test
    func quickScanRequiresTrustworthySpeedAndRejectsDifferentVIN() async throws {
        let missingSpeed = RecordingELMExecutor(
            responses: Self.quickScanResponses, speedResponses: ["NO DATA"]
        )
        let noSpeedService = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: missingSpeed))
        let evidence = try await noSpeedService.readQuickScan(context: Self.scanContext) { _ in }

        #expect(!evidence.isStationaryVerified)
        #expect(evidence.troubleCodes == nil)
        #expect(missingSpeed.commands == ["0100", "010D"])

        let executor = RecordingELMExecutor(responses: Self.quickScanResponses)
        let service = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: executor))
        let otherVehicle = QuickScanVehicleContext(savedVIN: "JTJYARBZ0L2000002", profileID: nil, profileVersion: nil)
        await #expect(throws: QuickScanInterruption.differentVehicle) {
            try await service.readQuickScan(context: otherVehicle) { _ in }
        }
        #expect(executor.commands == ["0100", "010D", "0900", "0902"])
    }

    @Test
    func quickScanCancellationReleasesLeaseForStandaloneTools() async throws {
        let executor = RecordingELMExecutor(responses: Self.quickScanResponses, delay: .milliseconds(5))
        let scheduler = OBDCommandScheduler(executor: executor)
        let service = StandardOBDDiagnosticService(scheduler: scheduler)
        let (stages, progress) = AsyncStream<QuickScanStage>.makeStream()
        let scan = Task {
            defer { progress.finish() }
            return try await service.readQuickScan(context: Self.scanContext) { stage in
                progress.yield(stage)
            }
        }
        for await stage in stages where stage == .checkingReadiness { break }
        scan.cancel()

        await #expect(throws: CancellationError.self) { try await scan.value }
        #expect(executor.commands.contains("020200") == false)
        #expect(await scheduler.activeOperationName == nil)
        #expect(try await service.readReadiness().isMILOn)
    }

    @Test
    func quickScanDisconnectionIsAnInterruption() async throws {
        let executor = RecordingELMExecutor(responses: Self.quickScanResponses, disconnectOn: "0101")
        let scheduler = OBDCommandScheduler(executor: executor)
        let service = StandardOBDDiagnosticService(scheduler: scheduler)

        await #expect(throws: QuickScanInterruption.connectionLost) {
            try await service.readQuickScan(context: Self.scanContext) { _ in }
        }
        #expect(executor.commands.last == "0101")
        #expect(await scheduler.activeOperationName == nil)
    }

    private static let scanContext = QuickScanVehicleContext(
        savedVIN: "JTJYARBZ0L2000001", profileID: nil, profileVersion: nil
    )

    private static let quickScanResponses = [
        "0100": "41 00 00 18 00 00",
        "010D": "41 0D 00",
        "0900": "49 00 40 00 00 00",
        "0902": "0: 49 02 01 4A 54 4A 59 41 52\n1: 42 5A 30 4C 32 30 30 30\n2: 30 30 31",
        "03": "43 01 71",
        "07": "47 03 00",
        "0A": "4A 00 00",
        "0101": "41 01 81 E0 A5 20",
        "020200": "42 02 00 01 71",
        "020400": "42 04 00 80",
        "020500": "42 05 00 78",
        "020C00": "42 0C 00 1C C8",
        "020D00": "42 0D 00 3E",
        "06": "46 A2 0B 7F 00 18 00 0A 00 32",
        "010C": "41 0C 0B B8"
    ]

    @Test
    func schedulerKeepsMultiCommandOperationLeasesContiguous() async throws {
        let executor = RecordingELMExecutor(delay: .milliseconds(10))
        let scheduler = OBDCommandScheduler(executor: executor)

        async let first: Void = scheduler.withExclusiveLease(named: "First") { session in
            _ = try await session.execute(ELMCommandRequest("A1"))
            _ = try await session.execute(ELMCommandRequest("A2"))
        }
        async let second: Void = scheduler.withExclusiveLease(named: "Second") { session in
            _ = try await session.execute(ELMCommandRequest("B1"))
            _ = try await session.execute(ELMCommandRequest("B2"))
        }
        _ = try await (first, second)

        #expect(
            executor.commands == ["A1", "A2", "B1", "B2"]
                || executor.commands == ["B1", "B2", "A1", "A2"]
        )
        #expect(executor.maximumConcurrentCommands == 1)
    }
}

private func diagnosticClient(
    codes: [APIParsedDiagnosticCode] = [],
    readiness: APIReadinessParseResponse = APIReadinessParseResponse(
        schemaVersion: "1",
        isMILOn: false,
        confirmedDTCCount: 0,
        ignitionType: .spark,
        monitors: []
    ),
    liveData: APILiveDataManifestResponse = APILiveDataManifestResponse(
        schemaVersion: "1", manifestID: "0000000000000000", catalogVersion: "fixture",
        profileID: nil, profileVersion: nil, signals: [], limitations: []
    ),
    mode06: APIMode06ParseResponse = APIMode06ParseResponse(
        schemaVersion: "1", catalogVersion: "fixture", results: []
    )
) -> FixtureDiagnosticParsingClient {
    FixtureDiagnosticParsingClient(
        troubleCodeResponse: APITroubleCodeParseResponse(
            schemaVersion: "1",
            catalogVersion: "test-1",
            codes: codes
        ),
        readinessResponse: readiness,
        liveDataResponse: liveData,
        mode06Response: mode06
    )
}

@MainActor
private final class RecordingELMExecutor: ELMCommandExecuting, @unchecked Sendable {
    private let responses: [String: String]
    private let delay: Duration
    private var speedResponses: [String]
    private let disconnectOn: String?
    private var activeCommands = 0

    private(set) var commands: [String] = []
    private(set) var requests: [ELMCommandRequest] = []
    private(set) var maximumConcurrentCommands = 0

    init(
        responses: [String: String] = [:],
        delay: Duration = .zero,
        speedResponses: [String] = [],
        disconnectOn: String? = nil
    ) {
        self.responses = responses
        self.delay = delay
        self.speedResponses = speedResponses
        self.disconnectOn = disconnectOn
    }

    func execute(_ request: ELMCommandRequest) async throws -> String {
        commands.append(request.command)
        requests.append(request)
        activeCommands += 1
        maximumConcurrentCommands = max(maximumConcurrentCommands, activeCommands)
        defer { activeCommands -= 1 }

        try await Task.sleep(for: delay)
        if disconnectOn == request.command { throw OBDTransportError.connectionFailed("Fixture disconnected") }
        if request.command == "010D", !speedResponses.isEmpty { return speedResponses.removeFirst() }
        return responses[request.command] ?? "OK"
    }
}

@MainActor
private final class InterruptedIdentityExecutor: ELMCommandExecuting, @unchecked Sendable {
    private(set) var commands: [String] = []
    private var interruptedMode09 = false

    func execute(_ request: ELMCommandRequest) async throws -> String {
        commands.append(request.command)
        switch request.command {
        case "ATDP":
            return "AUTO, ISO 15765-4 (CAN 11/500)"
        case "0100":
            return "41 00 18 18 00 01"
        case "0900" where !interruptedMode09:
            interruptedMode09 = true
            throw OBDTransportError.adapterRejectedCommand(
                command: "0900",
                response: "STOPPED"
            )
        case "0900":
            return "49 00 40 00 00 00"
        case "0902":
            return "0: 49 02 01 4A 54 4A 59 41 52\n1: 42 5A 30 4C 32 30 30 30\n2: 30 30 31"
        default:
            return "NO DATA"
        }
    }
}
