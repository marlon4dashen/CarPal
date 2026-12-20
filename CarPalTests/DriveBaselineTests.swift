import SwiftData
import Foundation
import Testing
@testable import CarPal

@MainActor
struct DriveBaselineTests {
    let vehicle = UUID()
    let anchor = Date(timeIntervalSince1970: 1_700_000_000)
    let day: Double = 86_400

    private func drive(_ ago: Double, vehicleID: UUID? = nil, simulated: Bool = true,
                       speed: Double = 30, rpm: Double = 1800, coolant: Double = 85,
                       cycles: Int = 12) -> Trip {
        let start = anchor.addingTimeInterval(-ago)
        var trip = Trip(id: UUID(), vehicleID: vehicleID ?? vehicle, name: "Test", simulated: simulated,
                        start: start, last: TripFrame(time: start, values: [:]))
        for i in 0...cycles {
            var values = ["vehicleSpeed": speed, "engineRPM": rpm, "coolantTemperature": coolant]
            let voltage = i.isMultiple(of: 4)
            if voltage { values["controlModuleVoltage"] = 13.8 }
            trip.record(TripFrame(time: start.addingTimeInterval(Double(i * 5)), values: values,
                                  scheduledExtra: voltage ? "controlModuleVoltage" : nil,
                                  rotationWidth: voltage ? 4 : nil))
        }
        trip.finish(incomplete: false)
        return trip
    }

    @Test func savedReportsAreReadOnlyAndPartitioned() async throws {
        let db = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(db)
        let target = drive(0, simulated: false)
        for index in 1...12 {
            try TripRecord.save(drive(day * Double(index), simulated: false), in: context)
        }
        for excluded in [target, drive(-day, simulated: false), drive(day),
                         drive(day, vehicleID: UUID(), simulated: false)] {
            try TripRecord.save(excluded, in: context)
        }
        let month = try await DriveBaseline.load(target, days: 30, in: context)
        let week = try await DriveBaseline.load(target, days: 7, in: context)
        #expect(month.comparisons.first?.count == 12)
        #expect(week.comparisons.first?.count == 7)
        #expect(!context.hasChanges)
    }

    @Test func rollingWindowsAndOneVotePerDrive() throws {
        let target = drive(0)
        let peers = [drive(day * 7, coolant: 83), drive(day * 7 + 1, coolant: 85),
                     drive(day * 30, coolant: 100, cycles: 100), drive(day * 90), drive(day * 365)]
        for (window, expected) in [(7, 1), (30, 3), (90, 4), (365, 5)] {
            var baseline = DriveBaseline(trip: target, days: window)
            for peer in peers + peers { baseline.include(peer) }
            let metric = try #require(baseline.comparisons.first { $0.key == "coolantTemperature" })
            #expect(metric.count == expected)
            #expect(metric.usual == (expected < 3 ? nil : 85.0))
        }
    }

    @Test func identityTimeAndOperatingConditions() {
        let target = drive(0)
        var baseline = DriveBaseline(trip: target, days: 30)
        var passenger = drive(day)
        passenger.role = .passenger
        var transit = drive(day)
        transit.role = .transit
        var active = drive(day)
        active.finished = false
        let rejected = [target, drive(0), drive(-day), drive(59), passenger, transit, active,
                        drive(day, vehicleID: UUID()), drive(day, simulated: false), drive(day, speed: 0),
                        drive(day, rpm: 0), drive(day, coolant: 69), drive(day, speed: 80),
                        drive(day, cycles: 11)]
        for peer in rejected { baseline.include(peer) }
        #expect(baseline.comparisons.first?.count == 0)
        baseline.include(drive(60))
        #expect(baseline.comparisons.first?.count == 1)
        #expect(DriveBaseline(trip: passenger, days: 30).comparisons.isEmpty)
        #expect(DriveBaseline(trip: drive(0, vehicleID: TripMonitor.personalID), days: 30).context == nil)
    }

    @Test func independentCoverageAndMatchedFrameMinimum() {
        var target = drive(0)
        target.partial = true
        var baseline = DriveBaseline(trip: target, days: 30)
        var peer = drive(day)
        peer.partial = true
        peer.stats["controlModuleVoltage"]?.covered = 29
        baseline.include(peer)
        #expect(baseline.comparisons.first { $0.key == "controlModuleVoltage" }?.count == 0)
        #expect(baseline.comparisons.first { $0.key == "coolantTemperature" }?.count == 1)
        baseline.include(drive(2 * day))
        #expect(baseline.comparisons.first { $0.key == "controlModuleVoltage" }?.count == 1)
        var values = target.frames[0].values
        values["controlModuleVoltage"] = .nan
        target.frames[0] = TripFrame(time: target.frames[0].time, values: values)
        let sparse = DriveBaseline(trip: target, days: 30)
        #expect(sparse.comparisons.map { $0.key } == ["coolantTemperature"])
        target.stats = [:]
        #expect(DriveBaseline(trip: target, days: 30).comparisons.isEmpty)
    }
}
