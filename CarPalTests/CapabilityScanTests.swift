import Foundation
import Testing
@testable import CarPal

@MainActor
private final class ScanExecutor: ELMCommandExecuting {
    var commands = [String]()
    var replies = ["010D": "41 0D 00"]
    var speeds = [String]()

    func execute(_ request: ELMCommandRequest) async throws -> String {
        commands.append(request.command)
        if request.command == "010D", !speeds.isEmpty { return speeds.removeFirst() }
        return replies[request.command] ?? "NO DATA"
    }

    func scan() async -> CapabilityScan {
        await CapabilityScan.run(in: OBDCommandSession(executor: self), simulated: true) { _ in }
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
