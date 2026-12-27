import Foundation
import Testing
@testable import CarPal

struct TripEvidenceSummaryTests {
    let start = Date(timeIntervalSince1970: 2_000_000_000)

    private func frame(_ second: Double, speed: Double?, rpm: Double?, fuel: Double? = nil,
                       coolant: Double? = nil) -> TripFrame {
        var values = [String: Double]()
        values["vehicleSpeed"] = speed
        values["engineRPM"] = rpm
        values["engineFuelRate"] = fuel
        values["coolantTemperature"] = coolant
        return TripFrame(time: start.addingTimeInterval(second), values: values)
    }

    @Test func waitingAndFuelSurvivePersistence() throws {
        let first = frame(0, speed: 20, rpm: 1000, fuel: 2, coolant: 18)
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: true, start: start, last: first)
        for point in [first,
                      frame(5, speed: 0, rpm: 800, fuel: 0.9, coolant: 20),
                      frame(10, speed: 0, rpm: 800, fuel: 0.9, coolant: 25),
                      frame(15, speed: 0, rpm: 800, fuel: 0.9, coolant: 30),
                      frame(20, speed: 20, rpm: 1000, fuel: 2, coolant: 40),
                      frame(25, speed: 20, rpm: 1000, fuel: 2, coolant: 80)] { trip.record(point) }
        let saved = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        let summary = try #require(saved.evidence)
        #expect(summary.waitingSeconds == 10)
        #expect(summary.runningWaitSeconds == 10)
        #expect(summary.movingSeconds == 5)
        #expect(summary.unknownSeconds == 10)
        #expect(abs(summary.idleFuelLitres - 0.0025) < 1e-8)
        #expect(summary.idleFuelSeconds == 10)
        #expect(summary.idleFuelLitres <= (saved.fuel?.litres ?? 0))
        #expect(summary.departureCoolantCelsius == 18)
        #expect(summary.referenceCrossingSeconds == 25)
        #expect(summary.coolantPoints.first?.time == 0)
    }

    @Test func unfinishedStopIsUnknownAfterInterruption() throws {
        let first = frame(0, speed: 20, rpm: 1000, coolant: 18)
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: true, start: start, last: first)
        trip.record(first)
        trip.record(frame(5, speed: 0, rpm: 800, coolant: 30))
        trip.record(frame(10, speed: 0, rpm: 800, coolant: 40))
        trip.interrupt()
        trip.record(frame(20, speed: 20, rpm: 1000, coolant: 80))
        trip.finish(incomplete: true)
        let evidence = try #require(trip.evidence)
        #expect(evidence.waitingSeconds == 0)
        #expect(evidence.unknownSeconds == 20)
        #expect(evidence.referenceCrossingSeconds == nil)
        #expect(evidence.coolantCoverageBroken)
        #expect(evidence.coolantPoints.last?.segment != evidence.coolantPoints.first?.segment)
    }
}
