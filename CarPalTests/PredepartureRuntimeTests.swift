import Foundation
import Testing
@testable import CarPal

@MainActor
struct PredepartureRuntimeTests {
    private struct Adapter: ELMCommandExecuting {
        let runtime: String
        let advertised: Bool

        func execute(_ request: ELMCommandRequest) async throws -> String {
            switch request.command {
            case "0100": return advertised ? "41 00 00 08 00 02" : "41 00 00 08 00 00"
            case "011F": return runtime
            default: throw DiagnosticCapabilityError.unsupported
            }
        }
    }

    private func reader(_ response: String, advertised: Bool = true) -> StandardOBDDiagnosticService {
        StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(
            executor: Adapter(runtime: response, advertised: advertised)))
    }

    @Test func decodesAdvertisedRuntime() async throws {
        let service = reader("41 1F 01 2C\n41 1F 01 2C")
        _ = try await service.readLiveDataManifest()
        #expect(try await service.readEngineRuntimeSeconds() == 300)
    }

    @Test(arguments: ["NO DATA", "41 1F 01", "41 1E 01 2C", "41 1F 01 2C\n41 1F 00 10"])
    func rejectsUnreliableRuntime(_ response: String) async throws {
        let service = reader(response)
        _ = try await service.readLiveDataManifest()
        #expect(try await service.readEngineRuntimeSeconds() == nil)
    }

    @Test func doesNotProbeUnadvertisedRuntime() async throws {
        let service = reader("41 1F 01 2C", advertised: false)
        _ = try await service.readLiveDataManifest()
        #expect(try await service.readEngineRuntimeSeconds() == nil)
    }
}

extension PredepartureRuntimeTests {
    @Test func parkedLexusFuelExcludesMissedIntervals() throws {
        let start = Date()
        func sample(_ second: Double, rate: Bool = true) -> TripFrame {
            var flow = FuelObservation(type: 1)
            flow.capture(.init(pid: 0x9D, command: "019D", outcome: .received, payloads: ["002F002F"]), delay: 0.3)
            return TripFrame(time: start.addingTimeInterval(second),
                             values: ["vehicleSpeed": 0, "engineRPM": 1395, "coolantTemperature": 20],
                             fuelObservation: rate ? flow : nil)
        }
        var run = try #require(DepartureEvidence(frame: sample(0), runtime: 25))
        let accepted = run.append(sample(5), runtime: 30)
        let missing = run.append(sample(10, rate: false), runtime: 35)
        let reset = run.append(sample(15), runtime: 1)
        let stale = run.append(sample(30), runtime: 55)
        #expect(accepted && missing)
        #expect(!reset && !stale)
        let saved = try JSONDecoder().decode(DepartureEvidence.self, from: JSONEncoder().encode(run))
        #expect(saved.seconds == 10)
        let fuel = try #require(saved.fuel)
        #expect(fuel.seconds == 5)
        #expect(fuel.provisional == true)
        #expect(abs(fuel.litres - 5 * 0.94 / 730) < 1e-9)
    }
}
