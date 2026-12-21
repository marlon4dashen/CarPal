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
        #expect(e.fromSpeed == 10 && e.toSpeed == 40 && e.seconds == 2)
        #expect(h.events[1].fromSpeed == 40 && h.events[1].toSpeed == 10 && h.events[1].seconds == 2)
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
        #expect(h.events.first?.seconds == 125)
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
        t.frames = [t.last]
        week.include(t, from: start, until: end)
        #expect(week.drives == 0)
        week.include(saved, from: start, until: end)
        #expect(week.drives == 1)
        #expect(week.total == 2)
        #expect(week.counts[.slowdown] == 1)
        #expect(week.counts[.acceleration] == 1)
    }

    private func legacy(_ samples: [TripFrame]) throws -> Trip {
        let first = try #require(samples.first)
        var t = Trip(id: UUID(), vehicleID: UUID(), name: "Saved", simulated: true, start: start, last: first)
        for sample in samples { t.record(sample) }
        t.finish(incomplete: false)
        t.habits = nil
        t.role = .driver
        let payload = try JSONEncoder().encode(t)
        #expect(!String(decoding: payload, as: UTF8.self).contains("\"habits\""))
        return try JSONDecoder().decode(Trip.self, from: payload)
    }

    @Test func historicalReplayUsesOriginalTimesAndNeverWritesBack() throws {
        var old = try legacy([frame(0, 10), frame(1, 25), frame(2, 40), frame(3, 25), frame(14, 0)])
        let data = try #require(old.resolvedHabits)
        #expect(data.events.map(\.kind) == [.acceleration, .slowdown])
        #expect(data.events.map(\.time) == [frame(1, 0).time, frame(3, 0).time])
        #expect(data.seconds == 3)
        #expect(old.resolvedHabits?.events.count == 2)
        #expect(old.habits == nil)
        #expect(data.events[0].nearby(old.route ?? []) == nil)
        var week = HabitWeek()
        for role in [TravelRole.unknown, .passenger, .transit, .driver] {
            old.role = role
            week.include(old, from: start, until: old.endTime)
        }
        #expect(week.total == 2 && week.replayed == 1 && week.drives == 1)
        old.habits = DrivingHabits()
        #expect(old.resolvedHabits?.events.isEmpty == true)
        var recent = Trip(id: UUID(), vehicleID: old.vehicleID, name: "New", simulated: true,
                          start: start, last: frame(0, 0))
        recent.record(frame(1, 19))
        recent.role = .driver
        recent.finish(incomplete: false)
        week.include(recent, from: start, until: old.endTime)
        #expect(week.total == 3 && week.drives == 2 && week.replayed == 1)
    }

    @Test func sparseHistoryCannotBridgeMissingSamplesOrInterruptions() throws {
        let missing = TripFrame(time: frame(1, 0).time, values: [:])
        var trip = try legacy([frame(0, 10), missing, frame(2, 40), frame(10, 0)])
        #expect(trip.resolvedHabits == nil)
        var interrupted = Trip(id: UUID(), vehicleID: UUID(), name: "Gap", simulated: true,
                               start: start, last: frame(0, 10))
        for i in 0...600 {
            if i == 1 { interrupted.interrupt() }
            interrupted.record(frame(i, i == 0 ? 10 : 40))
        }
        interrupted.finish(incomplete: false)
        interrupted.habits = nil
        #expect(interrupted.strideSize == 2)
        #expect(interrupted.resolvedHabits?.events.isEmpty == true)
        #expect(interrupted.resolvedHabits?.seconds == 598)
        trip.frames = [frame(0, 10), frame(2, 10), frame(1, 30)]
        #expect(trip.resolvedHabits == nil)
        trip.frames = [frame(0, 10), frame(1, 10)]
        #expect(trip.resolvedHabits?.events.isEmpty == true)
        trip.finished = false
        #expect(trip.resolvedHabits == nil)
    }

    @Test func stopUsesStationaryFixEvenWhenDetectionComesMinutesLater() throws {
        var trip = try legacy((0...27).map { frame(5 * $0, 0) })
        let event = try #require(trip.reportHabits?.events.first)
        #expect(event.time == frame(120, 0).time)
        #expect(event.displayTime == start)
        #expect(event.stopEnd == frame(135, 0).time)
        func fix(_ second: Int) -> RoutePoint {
            RoutePoint(time: start.addingTimeInterval(Double(second)), latitude: 43, longitude: -79)
        }
        #expect(event.nearby([fix(0), fix(120)])?.time == start)
        #expect(event.nearby([fix(-2)])?.time == fix(-2).time)
        #expect(event.location(in: [fix(-8), fix(136)])?.estimated == true)
        #expect(event.nearby([fix(-8)]) == nil)
        #expect(event.nearby([fix(-13), fix(136)]) == nil)
        #expect(event.nearby([fix(-8), fix(150)]) == nil)
        #expect(event.nearby([fix(-8), RoutePoint(time: fix(136).time, latitude: 43.002, longitude: -79)]) == nil)
        #expect(event.nearby([fix(35)])?.time == fix(35).time)
        trip.habits = trip.reportHabits
        trip.habits?.events[0].stopStart = nil
        let restored = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        #expect(restored.reportHabits?.events.first?.stopStart == start)
        #expect(restored.habits?.events.first?.stopStart == nil)
        trip.frames = [frame(0, 0), frame(135, 0)]
        #expect(trip.reportHabits?.events.first?.stopStart == nil)
        #expect(trip.reportHabits?.events.first?.nearby([fix(0)]) == nil)
    }

    @Test func longStopNeedsSavedRunningEvidence() throws {
        let stopped = try legacy((0...24).map { frame(5 * $0, 0) })
        #expect(stopped.resolvedHabits?.events.map(\.kind) == [.stop])
        let speeds = try legacy((0...24).map {
            TripFrame(time: frame(5 * $0, 0).time, values: ["vehicleSpeed": 0])
        })
        #expect(speeds.resolvedHabits?.hasRPM == false)
        #expect(speeds.resolvedHabits?.events.isEmpty == true)
    }
    #if DEBUG
    @Test func previewReplaysGentleChangesAndShortStopsWithoutSaving() throws {
        var trip = try legacy([frame(0, 0), frame(3, 6), frame(6, 0), frame(11, 0), frame(16, 0), frame(21, 0)])
        trip.habits = trip.resolvedHabits
        let preview = try #require(trip.replaySavedHabits(criteria: .preview))
        #expect(preview.events.map(\.kind) == [.acceleration, .slowdown, .stop])
        #expect(trip.resolvedHabits?.events.isEmpty == true)
        var week = HabitWeek()
        week.include(trip, from: start, until: trip.endTime)
        #expect(week.drives == 1 && week.total == 0)
        let sparse = try legacy([frame(0, 0), frame(10, 20), frame(23, 0)])
        #expect(sparse.resolvedHabits == nil)
        #expect(sparse.replaySavedHabits(criteria: .preview)?.events.map(\.kind) == [.acceleration])
    }
    #endif
}
