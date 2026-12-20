import Foundation
import Testing
@testable import CarPal

@MainActor
struct RepeatedRouteTests {
    private let vehicle = UUID()
    private func drive(_ day: Int, reverse: Bool = false, detour: Bool = false, minutes: Int = 10) -> Trip {
        let start = Date(timeIntervalSince1970: 1_700_000_000 + Double(day) * 86400)
        let seconds = Double(minutes * 60)
        let end = TripFrame(time: start.addingTimeInterval(seconds), values: [:])
        var trip = Trip(id: UUID(), vehicleID: vehicle, name: "Demo", simulated: true, start: start, last: end)
        trip.finished = true
        trip.observedSeconds = seconds
        trip.distance = 2.22
        trip.route = (0...40).map { i in
            let progress = Double(i) / 40
            let offset = detour ? 0.002 * sin(progress * .pi) : 0
            return RoutePoint(time: start.addingTimeInterval(progress * seconds),
                              latitude: 43 + 0.02 * (reverse ? 1 - progress : progress),
                              longitude: -79 + offset)
        }
        return trip
    }

    @Test func distinctDaysAndDailyMedians() {
        var routes = RepeatedRoute()
        for minutes in [10, 14, 14] { routes.include(drive(1, minutes: minutes)) }
        routes.include(drive(2, minutes: 8))
        #expect(routes.result == nil)
        routes.include(drive(3, minutes: 9))
        #expect(routes.result?.days == 3)
        #expect(routes.result?.medianMinutes == 9)
    }

    @Test func rejectsReversalsDetoursAndGaps() {
        var routes = RepeatedRoute()
        routes.include(drive(1))
        routes.include(drive(2))
        routes.include(drive(3, reverse: true))
        routes.include(drive(4, detour: true))
        var gap = drive(5)
        gap.route?.removeSubrange(10...20)
        routes.include(gap)
        var late = drive(6)
        late.route?.removeFirst(2)
        routes.include(late)
        #expect(routes.result == nil)
        routes.include(drive(7))
        #expect(routes.result?.days == 3)
        routes.include(drive(8, reverse: true))
        routes.include(drive(9, reverse: true))
        #expect(routes.result == nil)
    }
}
