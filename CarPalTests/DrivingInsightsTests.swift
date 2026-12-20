import Foundation
import SwiftData
import Testing
@testable import CarPal

@MainActor
struct DrivingInsightsTests {
    private let vehicle = UUID()

    private func report() -> DrivingInsights {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.firstWeekday = 2
        let date = calendar.date(from: DateComponents(year: 2026, month: 3, day: 18))!
        return DrivingInsights(vehicle: vehicle, simulated: true, now: date, calendar: calendar)
    }

    private func drive(_ start: Date, role: TravelRole = .driver) -> Trip {
        var trip = Trip(id: UUID(), vehicleID: vehicle, name: "Demo", simulated: true,
                        start: start, last: TripFrame(time: start, values: [:]))
        trip.role = role
        for (i, speed) in [0,0,25,0,0,0,35,0,0,0,30,0,0].enumerated() {
            trip.record(TripFrame(time: start.addingTimeInterval(Double(i * 5)), values: [
                "vehicleSpeed": Double(speed), "engineRPM": (7...9).contains(i) ? 0 : 1200
            ]))
        }
        trip.finish(incomplete: false)
        return trip
    }

    @Test func calendarBoundariesAndIsolation() {
        var r = report()
        #expect(r.anchor.timeIntervalSince(r.start) == 30 * 86400 - 3600)
        let current = drive(r.start)
        #expect(r.include(current) == true)
        #expect(!r.include(current) == true)
        r.include(drive(r.priorStart))
        r.include(drive(r.priorStart.addingTimeInterval(-1)))
        r.include(drive(r.anchor))
        r.include(drive(r.anchor.addingTimeInterval(-5)))
        for role in [TravelRole.unknown, .passenger, .transit] { r.include(drive(r.start, role: role)) }
        var real = DrivingInsights(vehicle: vehicle, simulated: false, now: r.anchor)
        #expect(!real.include(current) == true)
        var other = DrivingInsights(vehicle: UUID(), simulated: true, now: r.anchor)
        #expect(!other.include(current) == true)
        #expect(r.current.count == 1 && r.prior.count == 1)
        #expect(!r.canCompare)
        #expect(r.current.km != nil)
        #expect(r.current.shortCount == 1 && r.current.seconds == 60)
        for i in 1...4 {
            r.include(drive(r.start.addingTimeInterval(Double(i * 3600))))
            r.include(drive(r.priorStart.addingTimeInterval(Double(i * 3600))))
        }
        #expect(r.canCompare)
    }

    @Test func onlyCountsBracketedRunningStops() {
        var r = report()
        r.include(drive(r.start))
        #expect(r.current.beforeSeconds == 5)
        #expect(r.current.duringSeconds == 10)
        var delayed = drive(r.start)
        delayed.frames.removeFirst()
        r.include(delayed)
        var thin = drive(r.start)
        thin.strideSize = 2
        r.include(thin)
        var gap = drive(r.start)
        gap.frames.removeSubrange(3...5)
        gap.observedSeconds = 0
        r.include(gap)
        #expect(r.current.km == nil)
        #expect(r.current.beforeCount == 1 && r.current.stopsCount == 1)
    }

    @Test func codeStatesCountDistinctCheckedDrives() {
        var r = report()
        for i in 0...2 {
            var trip = drive(r.start.addingTimeInterval(Double(i * 3600)), role: .unknown)
            trip.codeChecks = 2
            let key = i == 0 ? "P0420 · Pending" : "P0420 · Confirmed"
            trip.events = [key, key, "X0420 · Confirmed", "P1234 · Unexpected"].map {
                TripEvent(time: trip.start, evidence: $0 + " — sample", action: "")
            }
            r.include(trip)
            r.include(trip)
        }
        #expect(r.checked == 3 && r.current.count == 0)
        #expect(r.warnings.count == 1)
        #expect(r.warnings.first?.state == "Confirmed")
        #expect(r.warnings.first?.count == 2)
        #expect(r.warnings.first?.first == r.start.addingTimeInterval(3600))
        #expect(r.warnings.first?.last == r.start.addingTimeInterval(7200))
    }

    @Test func roleCorrectionRebuildsWithoutStaleTotals() throws {
        let container = try ModelContainer(for: TripRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let db = ModelContext(container)
        var r = report()
        let trip = drive(r.start, role: .unknown)
        try TripRecord.save(trip, in: db)
        for role in [TravelRole.driver, .passenger] {
            try TripRecord.tag(trip, role: role, in: db)
            let records = try ModelContext(container).fetch(FetchDescriptor<TripRecord>())
            let saved = try #require(records.first?.trip)
            r = report()
            r.include(saved)
            #expect(r.current.count == (role == .driver ? 1 : 0))
        }
    }

    @Test func syntheticStopReplay() {
        var errors = [Double]()
        for index in 0..<20 {
            var r = report()
            let start = r.start.addingTimeInterval(Double(index * 86400))
            var trip = Trip(id: UUID(), vehicleID: vehicle, name: "Demo", simulated: true,
                            start: start, last: TripFrame(time: start, values: [:]))
            trip.role = .driver
            let duration = index < 16 ? 900 : 3200
            let stopped = (101 + index)..<(140 + 3 * index)
            for second in stride(from: 0, through: duration, by: 5) {
                trip.record(TripFrame(time: start.addingTimeInterval(Double(second)),
                    values: ["vehicleSpeed": stopped.contains(second) ? 0 : 40, "engineRPM": 1200]))
            }
            trip.finish(incomplete: false)
            r.include(trip)
            if r.current.stopsCount == 1 {
                errors.append(abs(r.current.duringSeconds - Double(stopped.count)))
            } else { #expect(trip.strideSize > 1) }
        }
        #expect(errors.count == 16)
        #expect(errors.allSatisfy { $0 <= 10 })
    }
}
