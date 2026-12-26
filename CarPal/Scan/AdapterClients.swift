import CoreBluetooth
import Foundation
import Observation

struct DiscoveredAdapter: Equatable, Sendable {
    let id: UUID
    let name: String
}

struct OBDSupportReport: Equatable, Sendable {
    let unavailableRequiredReadings: [String]
    let unavailableOptionalReadings: [String]

    nonisolated init(
        unavailableRequiredReadings: [String] = [],
        unavailableOptionalReadings: [String]
    ) {
        self.unavailableRequiredReadings = unavailableRequiredReadings
        self.unavailableOptionalReadings = unavailableOptionalReadings
    }
}

struct ELMCommandRequest: Equatable, Sendable {
    let command: String
    let timeout: Duration
    let acceptsAnyResponse: Bool
    let allowsNoData: Bool

    nonisolated init(
        _ command: String,
        timeout: Duration = .seconds(4),
        acceptsAnyResponse: Bool = false,
        allowsNoData: Bool = false
    ) {
        self.command = command
        self.timeout = timeout
        self.acceptsAnyResponse = acceptsAnyResponse
        self.allowsNoData = allowsNoData
    }
}

@MainActor
protocol BluetoothAdapterClient: Sendable {
    var connectionState: AdapterConnectionState { get }

    func setConnectionStateHandler(
        _ handler: (@MainActor @Sendable (AdapterConnectionState) -> Void)?
    )
    func discoverSupportedAdapter() async throws -> DiscoveredAdapter
    func connect(to adapter: DiscoveredAdapter) async throws
    func disconnect()
}

@MainActor
protocol ELMCommandExecuting: Sendable {
    func execute(_ request: ELMCommandRequest) async throws -> String
}

protocol OBDCapabilityDiscovering: Sendable {
    func discoverSupport() async throws -> OBDSupportReport
}

protocol TroubleCodeReading: Sendable {
    func readTroubleCodes() async throws -> TroubleCodeReport
}

protocol ReadinessReading: Sendable {
    func readReadiness() async throws -> ReadinessReport
}

protocol FreezeFrameReading: Sendable {
    func readFreezeFrame() async throws -> FreezeFrameReport
}

protocol LiveDataReading: Sendable {
    func readLiveDataManifest() async throws -> LiveDataManifest
    func readLiveDataSample(for signal: LiveDataSignal) async throws -> LiveDataSample
}

protocol Mode06Reading: Sendable {
    func readMode06() async throws -> Mode06Report
}

protocol DiagnosticProfileContextConfiguring: Sendable {
    func setDiagnosticProfile(id: String?, version: String?) async
}

protocol OBDSessionInitializing: Sendable {
    func initializeSession() async throws
}

struct OBDVehicleIdentity: Equatable, Sendable {
    let vin: String?
    let calibrationIDs: [String]
    let ecuNames: [String]
    let supportedModes: [Int]
    let protocolDescription: String?
}

protocol VehicleIdentityReading: Sendable {
    func readVehicleIdentity() async throws -> OBDVehicleIdentity
}

struct OBDCommandSession: Sendable {
    private let executeRequest: @Sendable (ELMCommandRequest) async throws -> String
    private let invalidateConnection: @Sendable () async -> Void

    nonisolated init(executor: any ELMCommandExecuting) {
        executeRequest = { request in
            try await executor.execute(request)
        }
        invalidateConnection = {
            await (executor as? any BluetoothAdapterClient)?.disconnect()
        }
    }

    nonisolated func invalidate() async { await invalidateConnection() }

    nonisolated func execute(_ request: ELMCommandRequest) async throws -> String {
        try Task.checkCancellation()
        let response = try await executeRequest(request)
        try Task.checkCancellation()
        return response
    }
}

actor OBDCommandScheduler {
    private let session: OBDCommandSession
    private var isLocked = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var activeOperationName: String?

    init(executor: any ELMCommandExecuting) {
        session = OBDCommandSession(executor: executor)
    }

    func execute(_ request: ELMCommandRequest) async throws -> String {
        try await withExclusiveLease(named: request.command) { session in
            try await session.execute(request)
        }
    }

    func withExclusiveAccess<Result: Sendable>(
        _ operation: @Sendable (OBDCommandSession) async throws -> Result
    ) async throws -> Result {
        try await withExclusiveLease(named: "Diagnostic operation", operation)
    }

    func withExclusiveLease<Result: Sendable>(
        named operationName: String,
        _ operation: @Sendable (OBDCommandSession) async throws -> Result
    ) async throws -> Result {
        try Task.checkCancellation()
        await acquire()
        activeOperationName = operationName
        defer {
            activeOperationName = nil
            release()
        }
        try Task.checkCancellation()
        return try await operation(session)
    }

    func withIdleLease<Result: Sendable>(
        named operationName: String,
        _ operation: @Sendable (OBDCommandSession) async throws -> Result
    ) async throws -> Result? {
        try Task.checkCancellation()
        guard !isLocked else { return nil }
        isLocked = true
        activeOperationName = operationName
        defer {
            activeOperationName = nil
            release()
        }
        return try await operation(session)
    }

    private func acquire() async {
        guard isLocked else {
            isLocked = true
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    private func release() {
        guard !waiters.isEmpty else {
            isLocked = false
            return
        }
        waiters.removeFirst().resume()
    }
}

// One vehicle per garage. Store neither VIN nor any telemetry in preferences.
struct AdapterBinding {
    let defaults: UserDefaults
    private let key = "CarPal.verifiedBLE.v1"

    func adapter(for vehicle: UUID) -> UUID? {
        guard let value = defaults.string(forKey: key) else { return nil }
        let ids = value.split(separator: "/")
        guard ids.count == 2, ids[0] == vehicle.uuidString else { return nil }
        return UUID(uuidString: String(ids[1]))
    }

    func save(_ adapter: UUID, for vehicle: UUID) {
        defaults.set(vehicle.uuidString + "/" + adapter.uuidString, forKey: key)
    }

    func clear() { defaults.removeObject(forKey: key) }
}

@MainActor
@Observable
final class AdapterSessionManager {
    private let client: any BluetoothAdapterClient
    private let initializer: any OBDSessionInitializing
    private(set) var connectionState: AdapterConnectionState
    private(set) var pairingRevision = 0
    @ObservationIgnored private var retry: Task<Void, Never>?

    // Wake the existing monitor directly from Core Bluetooth, even when SwiftUI
    // has no visible scene to recompute a task identifier. Never start another poller.
    func waitForAdapter(upTo limit: Duration) async {
        let timer = Task<Void, Never> {
            do { try await Task.sleep(for: limit) } catch { return }
        }
        retry = timer
        await withTaskCancellationHandler {
            await timer.value
        } onCancel: {
            timer.cancel()
        }
    }

    func wakeMonitor() { retry?.cancel() }
    private let binding = AdapterBinding(defaults: .standard)
    private var live: CoreBluetoothOBDClient? { client as? CoreBluetoothOBDClient }

    var radioPoweredOn: Bool { live?.radioState == .poweredOn }
    private var savedVehicle: UUID?

    var bluetoothIssue: String? {
        switch live?.radioState {
        case .poweredOff: "Bluetooth off"
        case .unauthorized: "Bluetooth access denied"
        case .unsupported: "Bluetooth unavailable"
        default: nil
        }
    }

    func rememberVerifiedAdapter(for vehicle: UUID) {
        guard let id = live?.connectedID, binding.adapter(for: vehicle) != id else { return }
        binding.save(id, for: vehicle)
        savedVehicle = vehicle
    }

    func hasBinding(for vehicle: UUID) -> Bool {
        live != nil && (savedVehicle == vehicle || binding.adapter(for: vehicle) != nil)
    }

    var startingBluetooth: Bool {
        live?.radioState == .unknown || live?.radioState == .resetting
    }

    func resumeAdapter(for vehicle: UUID) {
        guard let live, let id = binding.adapter(for: vehicle) else { return }
        live.arm(id)
    }

    func stopReconnecting() { live?.disarm() }

    func forgetAdapter() {
        guard let live else { return }
        binding.clear()
        savedVehicle = nil
        live.disconnect()
        pairingRevision += 1
    }
    private(set) var connectionGeneration = 0

    init(
        client: any BluetoothAdapterClient,
        initializer: any OBDSessionInitializing
    ) {
        self.client = client
        self.initializer = initializer
        connectionState = client.connectionState
        (client as? CoreBluetoothOBDClient)?.onReconnect = { [weak self] in self?.wakeMonitor() }
        client.setConnectionStateHandler { [weak self] state in
            guard let self else { return }
            if case .vehicleReady = self.connectionState,
               case .connected = state {
                return
            }
            self.connectionState = state
        }
    }

    func discoverSupportedAdapter() async throws -> DiscoveredAdapter {
        try await client.discoverSupportedAdapter()
    }

    func connect(to adapter: DiscoveredAdapter) async throws {
        try await client.connect(to: adapter)
    }

    @discardableResult
    func prepareConnection() async throws -> DiscoveredAdapter {
        let adapter = try await discoverSupportedAdapter()
        try await connect(to: adapter)
        try await initializer.initializeSession()
        markVehicleReady(adapterName: adapter.name)
        return adapter
    }

    func markVehicleReady(adapterName: String) {
        connectionGeneration += 1
        connectionState = .vehicleReady(name: adapterName)
    }

    func disconnect() {
        client.disconnect()
    }
}

enum MockScanScenario: String, CaseIterable, Sendable {
    case serviceSoon
    case lowTirePressure
    case healthy
    case incompleteData
    case warmUp
    case connectionFailure
    case moving
    case clusterNoData, clusterMalformed, clusterRejected, clusterTimeout, clusterSpeedUnknown, clusterDisconnected, clusterUnsupported, clusterMixed, clusterOtherCar
}

@MainActor
final class ScriptedMockAdapter: BluetoothAdapterClient, ELMCommandExecuting,
    OBDSessionInitializing, VehicleIdentityReading,
    @unchecked Sendable {
    private enum MockError: Error {
        case connectionInterrupted
    }

    private let scenario: MockScanScenario
    private let delay: Duration
    private var stateHandler: (@MainActor @Sendable (AdapterConnectionState) -> Void)?
    private var liveSampleIndex = 0
    private(set) var connectionState: AdapterConnectionState = .notChecked {
        didSet { stateHandler?(connectionState) }
    }

    init(scenario: MockScanScenario = .serviceSoon, delay: Duration = .milliseconds(650)) {
        self.scenario = scenario
        self.delay = delay
    }

    func setConnectionStateHandler(
        _ handler: (@MainActor @Sendable (AdapterConnectionState) -> Void)?
    ) {
        stateHandler = handler
        handler?(connectionState)
    }

    func discoverSupportedAdapter() async throws -> DiscoveredAdapter {
        connectionState = .searching
        try await pause()
        return DiscoveredAdapter(id: UUID(), name: "Veepeak OBDCheck BLE")
    }

    func connect(to adapter: DiscoveredAdapter) async throws {
        try await pause()
        if scenario == .connectionFailure {
            connectionState = .disconnected
            throw MockError.connectionInterrupted
        }
        connectionState = .connected(name: adapter.name)
    }

    func disconnect() {
        connectionState = .disconnected
    }

    func initializeSession() async throws {
        try await pause()
    }

    func execute(_ request: ELMCommandRequest) async throws -> String {
        try await Task.sleep(for: min(delay, .milliseconds(120)))
        guard case .connected = connectionState else {
            throw OBDTransportError.connectionFailed("Scripted adapter disconnected")
        }
        return switch request.command {
        case "ATZ", "ATI": "ELM327 v1.5"
        case "ATDP": "ISO 15765-4 CAN"
        case "ATDPN": scenario == .clusterUnsupported ? "A7" : "A6"
        case "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATH1", "ATSH7C0", "ATSH701", "ATSH700", "ATSH7DF": "OK"
        case "2129", "220103", "221017", "221018": try enhancedReply(request.command)
        case "0100": scenario == .incompleteData ? "41 00 B6 08 80 01" : "41 00 BE 18 80 01"
        case "0120": scenario == .incompleteData ? "41 20 00 00 00 01" : "41 20 00 02 00 01"
        case "0140": scenario == .incompleteData ? "41 40 00 00 00 00" : "41 40 40 00 00 00"
        case "0101":
            switch scenario {
            case .serviceSoon: "41 01 81 E0 A5 00"
            case .incompleteData: "41 01 00 E0 A5 20"
            default: "41 01 00 E0 A5 00"
            }
        case "0103": "41 03 02 00"
        case "0104": "41 04 3D"
        case "0105": scenario == .warmUp ? "41 05 5C" : "41 05 83"
        case "0106": "41 06 84"
        case "0107": "41 07 8B"
        case "010C": nextScriptedRPM()
        case "010D": scenario == .moving ? "41 0D 16" : scenario == .clusterSpeedUnknown ? "NO DATA" : "41 0D 00"
        case "0110": "41 10 01 A4"
        case "012F": scenario == .incompleteData ? "NO DATA" : "41 2F 9E"
        case "01A0": scenario == .incompleteData ? "NO DATA" : "41 A0 04 00 00 00"
        case "01A6": scenario == .incompleteData ? "NO DATA" : "41 A6 00 0C 93 60"
        case "0111": "41 11 2B"
        case "0142": "41 42 37 78"
        case "0900": "49 00 50 40 00 00"
        case "0902": "0: 49 02 01 4A 54 4A 59 41 52\n1: 42 5A 30 4C 32 30 30 30\n2: 30 30 31"
        case "0904": "49 04 01 43 41 4C 2D 4E 58 33 30 30 2D 54 45 53 54"
        case "090A": "49 0A 01 45 43 4D"
        case "03": scenario == .serviceSoon ? "43 01 71" : "43 00 00"
        case "07": scenario == .serviceSoon ? "47 03 00" : "47 00 00"
        case "0A": scenario == .incompleteData ? "NO DATA" : "4A 00 00"
        case "020200": scenario == .serviceSoon ? "42 02 00 01 71" : "NO DATA"
        case "020400": "42 04 00 78"
        case "020500": "42 05 00 80"
        case "020C00": "42 0C 00 1C C8"
        case "020D00": "42 0D 00 3E"
        case "06": "46 01 01 0B 00 18 00 0A 00 32\n46 A2 0B 7F 00 18 00 0A 00 32"
        default: "NO DATA"
        }
    }

    private func enhancedReply(_ command: String) throws -> String {
        if scenario == .clusterDisconnected {
            disconnect()
            throw OBDTransportError.connectionFailed("Scripted adapter disconnected")
        }
        if scenario == .clusterTimeout { throw OBDTransportError.commandTimedOut(command) }
        if scenario == .clusterNoData || (scenario == .clusterMixed && command == "220103") { return "NO DATA" }
        let address = ["2129": "7C8", "220103": "709", "221017": "708", "221018": "708"][command]!
        if scenario == .clusterMalformed || (scenario == .clusterMixed && command == "221018") { return address + "0161" }
        if scenario == .clusterRejected || (scenario == .clusterMixed && command == "221017") {
            return address + "037F" + command.prefix(2) + "11"
        }
        return ["2129": "7C803612938", "220103": "7090762010301001234",
                "221017": "708056210170020", "221018": "708056210180102"][command] ?? "NO DATA"
    }

    private func nextScriptedRPM() -> String {
        liveSampleIndex += 1
        let rpm = 740.0 + sin(Double(liveSampleIndex) / 2.4) * 55
        return String(format: "41 0C %04X", Int(rpm * 4))
    }

    func readVehicleIdentity() async throws -> OBDVehicleIdentity {
        try await pause()
        return OBDVehicleIdentity(
            vin: "JTJYARBZ0L2000001",
            calibrationIDs: ["CAL-NX300-TEST"],
            ecuNames: ["ECM"],
            supportedModes: [1, 3, 7, 9],
            protocolDescription: "ISO 15765-4 CAN"
        )
    }

    private func pause() async throws {
        try await Task.sleep(for: delay)
    }
}

@MainActor
final class VehicleIntegration {
    let sessionManager: AdapterSessionManager
    let identityReader: any VehicleIdentityReading
    let troubleCodeReader: any TroubleCodeReading
    let readinessReader: any ReadinessReading
    let freezeFrameReader: any FreezeFrameReading
    let liveDataReader: any LiveDataReading
    let mode06Reader: any Mode06Reading
    private let profileConfigurer: any DiagnosticProfileContextConfiguring

    init(
        adapterClient: any BluetoothAdapterClient,
        initializer: any OBDSessionInitializing,
        identityReader: any VehicleIdentityReading,
        troubleCodeReader: any TroubleCodeReading,
        readinessReader: any ReadinessReading,
        freezeFrameReader: any FreezeFrameReading,
        liveDataReader: any LiveDataReading,
        mode06Reader: any Mode06Reading,
        profileConfigurer: any DiagnosticProfileContextConfiguring
    ) {
        sessionManager = AdapterSessionManager(client: adapterClient, initializer: initializer)
        self.identityReader = identityReader
        self.troubleCodeReader = troubleCodeReader
        self.readinessReader = readinessReader
        self.freezeFrameReader = freezeFrameReader
        self.liveDataReader = liveDataReader
        self.mode06Reader = mode06Reader
        self.profileConfigurer = profileConfigurer
    }

    static func live() -> VehicleIntegration {
        let client = CoreBluetoothOBDClient()
        let scheduler = OBDCommandScheduler(executor: client)
        let service = StandardOBDDiagnosticService(scheduler: scheduler)
        return VehicleIntegration(
            adapterClient: client,
            initializer: service,
            identityReader: service,
            troubleCodeReader: service,
            readinessReader: service,
            freezeFrameReader: service,
            liveDataReader: service,
            mode06Reader: service,
            profileConfigurer: service
        )
    }

    static func scripted(
        scenario: MockScanScenario = .serviceSoon,
        delay: Duration = .milliseconds(650)
    ) -> VehicleIntegration {
        let mock = ScriptedMockAdapter(scenario: scenario, delay: delay)
        let service = StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: mock), usesScriptedMode06Catalog: true
        )
        return VehicleIntegration(
            adapterClient: mock,
            initializer: service,
            identityReader: service,
            troubleCodeReader: service,
            readinessReader: service,
            freezeFrameReader: service,
            liveDataReader: service,
            mode06Reader: service,
            profileConfigurer: service
        )
    }

    func configureDiagnosticProfile(id: String?, version: String?) async {
        await profileConfigurer.setDiagnosticProfile(id: id, version: version)
    }
}
