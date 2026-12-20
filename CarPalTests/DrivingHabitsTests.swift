import Foundation
import Testing
@testable import CarPal

@MainActor
struct DrivingHabitsTests {
    private let start = Date(timeIntervalSince1970: 1000000)

    private func frame(_ second: Int, _ speed: Double, rpm: Double = 850) -> TripFrame {
        TripFrame(time: start.addingTimeInterval(Double(second)),
                  values: ["vehicleSpeed": speed, "engineRPM": rpm])
    }

    @Test func continuousEventsCountOnceAndNearbyFixIsRequired() throws {
        var h = DrivingHabits()
        let speeds: [Double] = [10, 25, 40, 25, 10, 10, 22]
        for i in 1..<speeds.count {
            h.observe(frame(i - 1, speeds[i - 1]), frame(i, speeds[i]), interrupted: false)
        }
        #expect(h.events.map(\.kind) == [.acceleration, .slowdown, .acceleration])
        let e = try #require(h.events.first)
        let far = RoutePoint(time: e.time.addingTimeInterval(4), latitude: 0, longitude: 0)
        let near = RoutePoint(time: e.time.addingTimeInterval(-2), latitude: 1, longitude: 1)
        #expect(e.nearby([]) == nil)
        #expect(e.nearby([far]) == nil)
        #expect(e.nearby([far, near])?.time == near.time)
    }

    @Test func interruptionsGapsAndSpikesAreExcluded() {
        var h = DrivingHabits()
        h.observe(frame(0, 50), frame(1, 30), interrupted: true)
        h.observe(frame(1, 30), frame(7, 100), interrupted: false)
        h.observe(frame(7, 100), frame(8, 0), interrupted: false)
        h.observe(frame(8, 0), TripFrame(time: frame(9, 0).time, values: [:]), interrupted: false)
        #expect(h.seconds == 0)
        #expect(h.events.isEmpty)
    }

    @Test func longStopsRequireContinuousRunningEngine() {
        var h = DrivingHabits()
        for i in 1...130 {
            h.observe(frame(i - 1, 0), frame(i, 0, rpm: i == 10 ? 0 : 850), interrupted: i == 20)
        }
        #expect(h.events.isEmpty)
        for i in 131...145 {
            h.observe(frame(i - 1, 0), frame(i, 0), interrupted: false)
        }
        #expect(h.events.map(\.kind) == [.stop])
        #expect(h.events.first?.time == frame(140, 0).time)
    }

    @Test func eventsSurviveChartThinningAndOnlyFinishedDriverTripsCount() throws {
        var t = Trip(id: UUID(), vehicleID: UUID(), name: "Demo", simulated: true,
                     start: start, last: frame(0, 30))
        for i in 1...650 { t.record(frame(i, i == 2 ? 15 : 30)) }
        let end = t.last.time
        var week = HabitWeek()
        t.role = .driver
        week.include(t, from: start, until: end)
        t.finish(incomplete: false)
        #expect(t.frames.count < 600)
        let saved = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(t))
        for role in [TravelRole.unknown, .passenger, .transit] {
            t.role = role
            week.include(t, from: start, until: end)
        }
        week.include(saved, from: start.addingTimeInterval(1), until: end)
        week.include(saved, from: start, until: end.addingTimeInterval(-1))
        t.role = .driver
        t.habits = nil
        week.include(t, from: start, until: end)
        #expect(week.drives == 0)
        week.include(saved, from: start, until: end)
        #expect(week.drives == 1)
        #expect(week.total == 2)
        #expect(week.counts[.slowdown] == 1)
        #expect(week.counts[.acceleration] == 1)
    }
}
