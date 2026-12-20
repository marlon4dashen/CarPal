import Foundation
import Testing
@testable import CarPal

@MainActor
struct FuelSignalTests {
    private struct Adapter: ELMCommandExecuting {
        let response: String?
        func execute(_ request: ELMCommandRequest) async throws -> String {
            switch request.command {
            case "0100": return response == "air" ? "41 00 00 09 00 00" : "41 00 00 08 00 01"
            case "0110": return "41 10 04 D2"
            case "0120": return "41 20 00 00 00 01"
            case "0140": return response == nil ? "41 40 00 00 00 00" : "41 40 00 00 00 04"
            case "015E": if let response { return response }
            default: break
            }
            throw DiagnosticCapabilityError.unsupported
        }
    }

    private func service(_ response: String?) -> StandardOBDDiagnosticService {
        StandardOBDDiagnosticService(
            scheduler: OBDCommandScheduler(executor: Adapter(response: response)),
            diagnosticParsingClient: LocalDiagnosticParsingClient()
        )
    }

    @Test func airFlowWithoutDirectFuel() async throws {
        let reader = service("air")
        let manifest = try await reader.readLiveDataManifest()
        let signal = try #require(manifest.signals.first { $0.id == "massAirFlow" })
        let sample = try await reader.readLiveDataSample(for: signal)
        #expect(sample.value == 12.34)
        #expect(!manifest.signals.contains { $0.id == "engineFuelRate" })
    }

    @Test func missingFuelSupportStillAllowsSpeed() async throws {
        let manifest = try await service(nil).readLiveDataManifest()
        #expect(manifest.signals.map(\.id) == ["vehicleSpeed"])
    }

    @Test func discoversAndDecodesFuelRate() async throws {
        let reader = service("41 5E 00 64")
        let manifest = try await reader.readLiveDataManifest()
        let signal = try #require(manifest.signals.first { $0.id == "engineFuelRate" })
        #expect(signal.command == "015E" && signal.unit == "L/h")
        let sample = try await reader.readLiveDataSample(for: signal)
        #expect(sample.value == 5)
    }

    @Test(arguments: ["41 5E 00", "41 5D 00 64", "NO DATA"])
    func incompleteFuelIsNotZero(_ response: String) async throws {
        let reader = service(response)
        let manifest = try await reader.readLiveDataManifest()
        let signal = try #require(manifest.signals.first { $0.id == "engineFuelRate" })
        do {
            _ = try await reader.readLiveDataSample(for: signal)
            Issue.record("Invalid fuel response yielded a measurement")
        } catch let error as DiagnosticCapabilityError {
            #expect(error == (response == "NO DATA" ? .unsupported : .malformedResponse))
        }
    }
}
