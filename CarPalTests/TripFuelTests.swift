import Foundation
import Testing
@testable import CarPal

@MainActor
struct TripFuelTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Lexus: ELMCommandExecuting {
        var type = "415101"
        func execute(_ request: ELMCommandRequest) async throws -> String {
            switch request.command {
            case "0100": return "4100981A8013\r4100BE1FA813"
            case "0120": return "412080018001\r41209007B015"
            case "0140": return "4140FEDCAC11\r4140C40C0001"
            case "0180": return "41800204000D"
            case "0151": return type
            case "012F": return "412F5B"
            case "019D": return "419D000D001A"
            default: throw DiagnosticCapabilityError.unsupported
            }
        }
    }

    @Test func advertisedVehicleFlow() async throws {
        let reader = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: Lexus()))
        let manifest = try await reader.readLiveDataManifest()
        #expect(!manifest.signals.contains { $0.id == "engineFuelRate" })
        let plan = try await reader.fuelPlan(profileGasoline: false, direct: false)
        #expect(plan.type == 1 && plan.flow && plan.tank)
        let tank = try await reader.readFuelPID(0x2F)
        #expect(tank.payloads == ["5B"])
        let reply = try await reader.readFuelPID(0x9D)
        var observation = FuelObservation(type: plan.type)
        observation.capture(reply, delay: 1)
        #expect(observation.engineWord == 13 && observation.vehicleWord == 26)
        let rate = try #require(observation.provisionalRate)
        #expect(abs(rate - 0.52 * 3600 / 730) < 1e-9)
        let direct = try await reader.fuelPlan(profileGasoline: true, direct: true)
        #expect(!direct.flow)
    }

    @Test(arguments: ["415104", "415101\r415104"])
    func conflictOverridesProfile(response: String) async throws {
        let reader = StandardOBDDiagnosticService(scheduler: OBDCommandScheduler(executor: Lexus(type: response)))
        _ = try await reader.readLiveDataManifest()
        let plan = try await reader.fuelPlan(profileGasoline: true, direct: false)
        #expect(!plan.flow)
    }

    private func frame(_ second: Double, delay: Double = 0.2, payloads: [String] = ["000D000D"],
                       direct: Double? = nil, speed: Double = 48) -> TripFrame {
        var obs = FuelObservation(type: 1, tank: 91)
        obs.capture(.init(pid: 0x9D, command: "019D", outcome: .received, payloads: payloads), delay: delay)
        var values = ["vehicleSpeed": speed, "engineRPM": 1200, "massAirFlow": 3.96]
        values["engineFuelRate"] = direct
        return TripFrame(time: start.addingTimeInterval(second), values: values, fuelObservation: obs)
    }

    @Test func invalidAndUnpaired() {
        var total: FuelTotals?
        for invalid in [frame(10.01), frame(10, delay: 1.01), frame(1, delay: -1),
                        frame(1, payloads: ["000DFFFF"]), frame(1, payloads: ["000D"]),
                        frame(1, payloads: ["000D000D", "001A001A"]), frame(1, payloads: [])] {
            FuelTotals.integrate(previous: frame(0), current: invalid, interrupted: false, into: &total)
        }
        FuelTotals.integrate(previous: frame(0), current: frame(1), interrupted: true, into: &total)
        #expect(total == nil)
        FuelTotals.integrate(previous: frame(0, speed: 0), current: frame(10, delay: 1, speed: 0), interrupted: false, into: &total)
        #expect(total?.seconds == 10 && total?.km == 0)
        #expect(abs((total?.litres ?? 0) - 2.6 / 730) < 1e-9)
        var direct: FuelTotals?
        FuelTotals.integrate(previous: frame(0, direct: 3.6), current: frame(10, direct: 3.6), interrupted: false, into: &direct)
        #expect(direct?.litres == 0.01 && direct?.provisional != true)
    }

    @Test func retainedExportAfterRecovery() throws {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "private car", simulated: false,
                        start: start, last: frame(0))
        for i in 0...720 {
            if i == 360 {
                trip = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
            }
            trip.record(frame(Double(i * 5)))
        }
        trip.finish(incomplete: false)
        let summary = FuelSummary(trip: trip)
        #expect(summary.provisional && !summary.partial)
        #expect(abs((summary.litres ?? 0) - 936 / 730) < 1e-9)
        #expect(abs(summary.fuelKM - 48) < 1e-9)
        var week = FuelSummary(vehicle: trip.vehicleID, simulated: false, now: trip.endTime)
        week.include(trip)
        #expect(week.count == 1 && week.litres == summary.litres)
        #expect(week.provisional && !week.partial)
        #expect(week.gasoline)
        let data = try TripFuelExport(trip).data()
        let text = String(decoding: data, as: UTF8.self)
        for forbidden in [trip.name, trip.id.uuidString, trip.vehicleID.uuidString, "VIN", "route", "latitude", "longitude", "1800000000"] {
            #expect(!text.contains(forbidden))
        }
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let samples = try #require(json["samples"] as? [[String: Any]])
        #expect(samples.count == trip.frames.count && samples.count < 721)
        #expect(json["recordedFrames"] as? Int == 721)
        #expect(json["retentionStride"] as? Int == 2)
        #expect(json["coveredSeconds"] as? Double == 3600)
        #expect(samples.last?["elapsedSeconds"] as? Double == 3600)
        #expect(samples.first?["raw019D"] as? Int == 13)
        #expect(samples.first?["raw012F"] as? Int == 91)
        #expect(samples.first?["raw0151"] as? Int == 1)
        #expect(json["source"] as? String == "019D")
    }

    @Test func dashboardFuelExport() throws {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Private", simulated: true,
                        start: start, last: frame(0))
        for i in 0...180 {
            let word = String(format: "%04X", 41 + (i % 30 < 11 ? 1 : 0))
            trip.record(frame(Double(i * 10), payloads: ["000D" + word]))
        }
        trip.finish(incomplete: false)
        let row = TripRecord(trip, data: try JSONEncoder().encode(trip))
        let restored = try #require(row.trip)
        let report = TripFuelExport(restored)
        let price = FuelPrice(effective: start, cadPerLitre: 1.70)
        let cost = try #require(FuelSummary(trip: restored).cost(prices: [price]))
        #expect(abs(cost - 3.468) < 1e-8)
        let summary = FuelSummary(trip: restored)
        let future = FuelPrice(effective: start.addingTimeInterval(60), cadPerLitre: 2)
        #expect(summary.appliedManualPrice([future, price])?.cadPerLitre == 1.70)
        #expect(summary.appliedManualPrice([future]) == nil)
        #expect(summary.gasoline)
        #expect(report.samples.count == 181)
        #expect(report.samples.first?.engineWord019D == 13)
        #expect(report.samples.first?.raw019D == 42)
        #expect(report.simulated && report.provisional && !report.partial)
        let bytes = try report.data()
        Attachment.record(bytes, named: "CarPal-Fuel.json")
        let reopened = try #require(row.trip)
        #expect(try TripFuelExport(reopened).data() == bytes)
    }

    @Test func legacyNoFlowAndProfileFallback() throws {
        var observation = FuelObservation(profileGasoline: true)
        observation.capture(.init(pid: 0x9D, command: "019D", outcome: .received, payloads: ["00000000"]), delay: 1)
        #expect(observation.provisionalRate == 0)
        observation.type = 4
        #expect(observation.provisionalRate == nil)
        let raw = Data(#"{"time":0,"values":{"vehicleSpeed":50}}"#.utf8)
        let legacy = try JSONDecoder().decode(TripFrame.self, from: raw)
        #expect(legacy.fuelObservation == nil)
        let oldTotals = try JSONDecoder().decode(FuelTotals.self, from: Data(#"{"seconds":60,"litres":1,"km":2}"#.utf8))
        #expect(oldTotals.provisional == nil && oldTotals.litres == 1)
    }

    @Test func missingDataRemainsUnknown() throws {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: false,
                        start: start, last: frame(0))
        trip.record(frame(0))
        trip.record(frame(5, payloads: []))
        trip.record(frame(10))
        #expect(trip.fuel == nil)
        trip.record(frame(15))
        let summary = FuelSummary(trip: trip)
        #expect(summary.partial && summary.provisional)
        #expect(trip.fuel?.seconds == 5)
        #expect(summary.cost(prices: []) == nil)
    }
}
