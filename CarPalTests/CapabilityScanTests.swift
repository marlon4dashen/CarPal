import Foundation
import Testing
@testable import CarPal

@MainActor
private final class ScanExecutor: ELMCommandExecuting, BluetoothAdapterClient {
    var commands = [String]()
    var replies = ["010D": "41 0D 00"]
    var speeds = [String]()
    var beforeCommand: ((String) throws -> Void)?
    private(set) var disconnectCount = 0
    var connectionState: AdapterConnectionState { .disconnected }
    func setConnectionStateHandler(_ handler: (@MainActor @Sendable (AdapterConnectionState) -> Void)?) {}
    func discoverSupportedAdapter() async throws -> DiscoveredAdapter { throw CancellationError() }
    func connect(to adapter: DiscoveredAdapter) async throws {}
    func disconnect() { disconnectCount += 1 }

    func execute(_ request: ELMCommandRequest) async throws -> String {
        commands.append(request.command)
        try beforeCommand?(request.command)
        if request.command == "010D", !speeds.isEmpty { return speeds.removeFirst() }
        return replies[request.command] ?? "NO DATA"
    }

    func scan(checkCluster: Bool = false) async -> CapabilityScan {
        await CapabilityScan.run(in: OBDCommandSession(executor: self), simulated: true, checkCluster: checkCluster) { _ in }
    }
}

@MainActor
struct CapabilityScanTests {
    @Test func allPagesAndFallbackProbesWithoutIdentity() async throws {
        let adapter = ScanExecutor()
        adapter.replies["0100"] = "41 00 80 00 00 00"
        adapter.replies["01E0"] = "41 E0 80 00 00 03"
        adapter.replies["015E"] = "41 5E 00 14"
        adapter.replies["0110"] = "41 10 01 2C"
        adapter.replies["012F"] = "41 2F FF"
        adapter.replies["0101"] = "JTJYARBZ0L2000001"
        let service = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: adapter))
        let result = try await service.scanCapabilities(simulated: true) { _ in }
        #expect(result.state == .complete)
        #expect(result.simulated)
        #expect(result.pages.map(\.pid) == [0, 32, 64, 96, 128, 160, 192, 224])
        #expect(result.advertised == [1, 225, 255])
        #expect(result.checks.map(\.pid) == CapabilityScan.probes + [1, 225, 255])
        #expect(result.checks.first { $0.pid == 0x5E }?.value == "1.00 L/h")
        #expect(result.checks.first { $0.pid == 0x10 }?.value == "3.00 g/s")
        #expect(result.checks.first { $0.pid == 0x2F }?.value == "100.0%")
        #expect(adapter.commands.allSatisfy { $0.hasPrefix("01") && $0.count == 4 })
        let json = String(decoding: try result.data(), as: UTF8.self)
        #expect(!json.contains("JTJYARBZ0L2000001"))
    }

    @Test func malformedAndMissingAreDistinct() async {
        let adapter = ScanExecutor()
        adapter.replies["0100"] = "41 00 FF FF FF"
        adapter.replies["015E"] = "41 5E 01"
        adapter.replies["0110"] = "41 0F 10 10"
        let result = await adapter.scan()
        #expect(result.pages.first?.outcome == .malformed)
        #expect(result.advertised.isEmpty)
        #expect(result.checks.first { $0.pid == 0x5E }?.outcome == .malformed)
        #expect(result.checks.first { $0.pid == 0x10 }?.outcome == .malformed)
        #expect(result.checks.first { $0.pid == 0x2F }?.outcome == .noData)
        #expect(result.checks.allSatisfy { !$0.received && $0.value == nil })
    }

    @Test func noDataStillAttemptsFallbacks() async {
        let adapter = ScanExecutor()
        let result = await adapter.scan()
        #expect(result.pages.count == 8)
        #expect(result.checks.map(\.pid) == CapabilityScan.probes)
        #expect(result.checks.allSatisfy { $0.outcome == .noData })
    }

    @Test func stationaryEvidenceRequiredThroughout() async {
        for speed in ["NO DATA", "41 0D", "41 0D 01"] {
            let adapter = ScanExecutor()
            adapter.speeds = [speed]
            let result = await adapter.scan()
            #expect(result.state == (speed == "41 0D 01" ? .moving : .speedUnknown))
            #expect(adapter.commands == ["010D"])
        }
        let adapter = ScanExecutor()
        adapter.speeds = ["41 0D 00", "41 0D 03"]
        let result = await adapter.scan()
        #expect(result.state == .moving)
        #expect(result.checks.isEmpty)
        #expect(adapter.commands.last == "010D")
    }

    @Test func eligibleScanRestoresStandardAddressBetweenReads() async throws {
        let adapter = ScanExecutor()
        adapter.replies.merge(["ATDPN": "A6", "ATH1": "OK", "ATSH7C0": "OK",
                               "2129": "7C8 03 61 29 38", "ATSH701": "OK", "ATSH700": "OK",
                               "220103": "7090762010301001234", "221017": "708056210170020", "221018":"708056210180102",
                               "ATSH7DF": "OK", "ATH0": "OK"],
                              uniquingKeysWith: { _, new in new })
        let baseline = await adapter.scan()
        #expect(baseline.cluster == nil)
        #expect(!adapter.commands.contains("2129"))
        adapter.commands = []
        let result = await adapter.scan(checkCluster: true)
        #expect(result.state == .complete)
        #expect(result.cluster?.first?.outcome == .received)
        #expect(result.cluster?.first?.response == "7C8 03 61 29 38")
        #expect(Array(adapter.commands.suffix(25)) == ["ATDPN", "010D", "ATH1", "ATSH7C0", "2129", "ATSH7DF", "ATH0", "010D", "ATH1", "ATSH701", "220103", "ATSH7DF", "ATH0", "010D", "ATH1", "ATSH700", "221017", "ATSH7DF", "ATH0", "010D", "ATH1", "ATSH700", "221018", "ATSH7DF", "ATH0"])
        let json = String(decoding: try result.data(), as: UTF8.self)
        #expect(json.contains("7C0") && json.contains("2129"))
        #expect(json.contains("7C8 03 61 29 38"))
        #expect(!json.contains("litres"))
    }

    @Test func clusterRequiresVerifiedProtocol() async {
        let adapter = ScanExecutor()
        adapter.replies["ATDPN"] = "A7"
        let result = await adapter.scan(checkCluster: true)
        #expect(result.cluster?.first?.outcome == .unsupportedProtocol)
        #expect(adapter.commands.last == "ATDPN")
        #expect(!adapter.commands.contains("2129"))
    }

    @Test func clusterParserRequiresExpectedAddressServiceAndLength() {
        for raw in ["7E803612938", "7C803622938", "7C8036128FF", "7C80161",
                    "7C8036129", "7C803612938\n7C803612939"] {
            #expect(CapabilityScan.parseCluster(raw).0 == .malformed)
        }
        #expect(CapabilityScan.parseCluster("7C803612938").1 == "7C8 03 61 29 38")
        #expect(CapabilityScan.parseCluster("7C8026129").0 == .malformed)
        #expect(CapabilityScan.parseCluster("7C8037F2111").0 == .rejected)
        #expect(CapabilityScan.parseCluster("NO DATA").0 == .noData)
        #expect(CapabilityScan.parseCluster("7C803612938\n7E803612939").1 == "7C8 03 61 29 38")
    }

    private func configuredClusterAdapter() -> ScanExecutor {
        let adapter = ScanExecutor()
        adapter.replies.merge(["ATDPN": "A6", "ATH1": "OK", "ATSH7C0": "OK",
                               "2129": "7C803612938", "ATSH7DF": "OK", "ATH0": "OK"],
                              uniquingKeysWith: { _, new in new })
        return adapter
    }

    @Test func movementBetweenEnhancedRequestsStopsFutureRequests() async {
        let adapter = configuredClusterAdapter()
        adapter.beforeCommand = { [weak adapter] command in
            if command == "ATH0" { adapter?.replies["010D"] = "410D01" }
        }
        let result = await adapter.scan(checkCluster: true)
        #expect(result.state == .moving)
        #expect(result.cluster?.map(\.command) == ["2129"])
        #expect(Array(adapter.commands.suffix(4)) == ["2129", "ATSH7DF", "ATH0", "010D"])
        #expect(adapter.disconnectCount == 0)
    }

    @Test func cancelDuringEnhancedReadRestoresAddressBeforeReturning() async {
        let adapter = configuredClusterAdapter()
        adapter.beforeCommand = { command in
            if command == "2129" { withUnsafeCurrentTask { $0?.cancel() } }
        }
        let task = Task { await adapter.scan(checkCluster: true) }
        let result = await task.value
        #expect(result.state == .stopped)
        #expect(result.cluster?.isEmpty == true)
        #expect(Array(adapter.commands.suffix(3)) == ["2129", "ATSH7DF", "ATH0"])
        #expect(adapter.disconnectCount == 0)
    }

    @Test func failedRestorationDisconnectsAndStopsRemainingProbes() async {
        let adapter = configuredClusterAdapter()
        adapter.replies["ATSH7DF"] = "?"
        let result = await adapter.scan(checkCluster: true)
        #expect(result.state == .disconnected)
        #expect(result.cluster?.map(\.command) == ["2129"])
        #expect(adapter.disconnectCount == 1)
        #expect(Array(adapter.commands.suffix(3)) == ["2129", "ATSH7DF", "ATH0"])
    }

    @Test func enhancedReadTimeoutDisconnectsAndPreservesOutcome() async {
        let adapter = configuredClusterAdapter()
        adapter.beforeCommand = { command in
            if command == "2129" { throw OBDTransportError.commandTimedOut(command) }
        }
        let result = await adapter.scan(checkCluster: true)
        #expect(result.state == .disconnected)
        #expect(result.cluster?.first?.outcome == .timeout)
        #expect(adapter.disconnectCount == 1)
        #expect(Array(adapter.commands.suffix(3)) == ["2129", "ATSH7DF", "ATH0"])
    }

    @Test func cancellationStopsBeforeNextRequest() async {
        let adapter = ScanExecutor()
        let session = OBDCommandSession(executor: adapter)
        let task = Task {
            await CapabilityScan.run(in: session, simulated: true) { _ in
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
        let result = await task.value
        #expect(result.state == .stopped)
        #expect(adapter.commands == ["010D", "0100"])
    }
}
