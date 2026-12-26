import Foundation
import Testing
@testable import CarPal

@MainActor
struct FuelSummaryTests {
    private let id = UUID()
    private let epoch = Date(timeIntervalSince1970: 1_800_000_000)
    private func drive(_ date: Date, rate: Double? = 6, speed: Double = 60, steps: Int = 360,
                       vehicle: UUID? = nil, simulated: Bool = true) -> Trip {
        var values = ["vehicleSpeed": speed, "engineRPM": 1400.0]
        values["engineFuelRate"] = rate
        var trip = Trip(id: UUID(), vehicleID: vehicle ?? id, name: "Demo", simulated: simulated,
                        start: date, last: TripFrame(time: date, values: values))
        for i in 0...steps {
            trip.record(TripFrame(time: date.addingTimeInterval(Double(i * 10)), values: values))
        }
        trip.finish(incomplete: false)
        return trip
    }

    @Test func trapezoidAndMissingIntervals() throws {
        func frame(_ dt: Double, _ rate: Double?, _ speed: Double? = 60) -> TripFrame {
            var values = [String: Double]()
            values["engineFuelRate"] = rate
            values["vehicleSpeed"] = speed
            return TripFrame(time: epoch.addingTimeInterval(dt), values: values)
        }
        var fuel: FuelTotals?
        let start = frame(0, 4, 0)
        for bad in [frame(0, 4), frame(11, 4), frame(5, nil), frame(5, -1), frame(5, .nan),
                    frame(5, .infinity), frame(5, 4, nil), frame(5, 4, -1)] {
            FuelTotals.integrate(previous: start, current: bad, interrupted: false, into: &fuel)
        }
        FuelTotals.integrate(previous: start, current: frame(10, 8), interrupted: true, into: &fuel)
        #expect(fuel == nil)
        FuelTotals.integrate(previous: start, current: frame(10, 8), interrupted: false, into: &fuel)
        let value = try #require(fuel)
        #expect(value.seconds == 10)
        #expect(abs(value.litres - 6 / 360.0) < 1e-8)
        #expect(abs(value.km - 30 / 360.0) < 1e-8)
    }

    @Test func idleThinningAndLegacyPayload() throws {
        let idle = FuelSummary(trip: drive(epoch, rate: 1, speed: 0))
        #expect(abs((idle.litres ?? 0) - 1) < 1e-8)
        #expect(idle.per100 == nil)
        let trip = drive(epoch, steps: 720)
        #expect(trip.strideSize > 1)
        #expect(abs((trip.fuel?.litres ?? 0) - 12) < 1e-8)
        let data = try JSONEncoder().encode(drive(epoch, rate: nil))
        let old = FuelSummary(trip: try JSONDecoder().decode(Trip.self, from: data))
        #expect(old.litres == nil && old.per100 == nil && old.cost(prices: []) == nil)
        #expect(abs((old.km ?? 0) - 60) < 1e-8)
    }

    @Test func historicalSurveyNeverUsesFutureOrExpiredPrice() {
        let summary = FuelSummary(trip: drive(epoch))
        let expired = FuelPrice(effective: epoch.addingTimeInterval(-9 * 86400), cadPerLitre: 1)
        let recent = FuelPrice(effective: epoch.addingTimeInterval(-5 * 86400), cadPerLitre: 1.5)
        let future = FuelPrice(effective: epoch.addingTimeInterval(100), cadPerLitre: 2)
        #expect(summary.cost(prices: [expired, future], regional: true) == nil)
        #expect(abs((summary.cost(prices: [expired, recent, future], regional: true) ?? 0) - 9) < 1e-8)
    }

    @Test func calendarWindowPricingAndIsolation() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.firstWeekday = 2
        let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 18))!
        var week = FuelSummary(vehicle: id, simulated: true, now: now, calendar: calendar)
        let begin = week.start
        #expect(calendar.component(.weekday, from: begin) == 2)
        let first = drive(begin)
        week.include(first)
        week.include(first)
        week.include(drive(begin.addingTimeInterval(-1)))
        week.include(drive(now))
        week.include(drive(begin, simulated: false))
        week.include(drive(begin, vehicle: UUID()))
        var passenger = drive(begin)
        passenger.role = .passenger
        week.include(passenger)
        let day2 = begin.addingTimeInterval(86400)
        week.include(drive(day2, rate: 3, speed: 15))
        #expect(week.count == 2 && week.fuelCount == 2 && !week.partial)
        #expect(week.firstFuelDate == begin)
        #expect(abs((week.per100 ?? 0) - 12) < 1e-8)
        let newer = FuelPrice(effective: day2, cadPerLitre: 2)
        #expect(week.cost(prices: [newer]) == nil)
        let older = FuelPrice(effective: begin, cadPerLitre: 1.5)
        #expect(abs((week.cost(prices: [older, newer]) ?? 0) - 15) < 1e-8)
        week.include(drive(day2.addingTimeInterval(86400), rate: nil))
        #expect(week.partial && week.count == 3 && week.fuelCount == 2)
        #expect(abs((week.km ?? 0) - 135) < 1e-8)
        #expect(abs(week.fuelKM - 75) < 1e-8)
    }
    @Test func mixedProvisionalTotalsAndDatedPricesInEitherOrder() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.firstWeekday = 2
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 18))!
        let first = calendar.dateInterval(of: .weekOfYear, for: now)!.start
        let second = first.addingTimeInterval(86400)
        var direct = drive(first, rate: 2, speed: 20)
        direct.reportedFuelType = 1
        var provisional = drive(second, rate: nil, speed: 30)
        provisional.reportedFuelType = 1
        provisional.fuel = FuelTotals(provisional: true, litres: 3, km: 30, seconds: 3600)
        let missing = drive(second.addingTimeInterval(86400), rate: nil)
        let earlier = FuelPrice(effective: first, cadPerLitre: 1.5)
        let later = FuelPrice(effective: second, cadPerLitre: 1.6)
        for trips in [[direct, provisional], [provisional, direct]] {
            var week = FuelSummary(vehicle: id, simulated: true, now: now, calendar: calendar)
            trips.forEach { week.include($0) }
            week.include(provisional)
            #expect(week.count == 2 && week.fuelCount == 2 && !week.partial)
            #expect(week.provisional && week.direct && week.gasoline)
            #expect(week.supportsRegionalGrade("Regular Unleaded Gasoline"))
            #expect(!week.supportsRegionalGrade("Diesel"))
            #expect(abs((week.litres ?? 0) - 5) < 1e-8)
            #expect(abs((week.per100 ?? 0) - 10) < 1e-8)
            #expect(abs((week.cost(prices: [earlier, later]) ?? 0) - 7.8) < 1e-8)
            #expect(week.cost(prices: [later]) == nil)
            week.include(missing)
            #expect(week.partial && week.provisional && week.count == 3 && week.fuelCount == 2)
            #expect(abs((week.cost(prices: [later, earlier]) ?? 0) - 7.8) < 1e-8)
        }
    }
}
