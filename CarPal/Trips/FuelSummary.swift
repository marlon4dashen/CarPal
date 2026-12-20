import Foundation

/// Only intervals with both speed and fuel rate at both endpoints contribute.
struct FuelTotals: Codable {
    var litres = 0.0
    var km = 0.0
    var seconds = 0.0

    static func integrate(previous: TripFrame, current: TripFrame, interrupted: Bool, into total: inout Self?) {
        let dt = current.time.timeIntervalSince(previous.time)
        guard !interrupted, dt > 0, dt <= 10,
              let a = previous.values["engineFuelRate"], let b = current.values["engineFuelRate"],
              let u = previous.speed, let v = current.speed,
              (0...3276.75).contains(a), (0...3276.75).contains(b),
              (0...255).contains(u), (0...255).contains(v) else { return }
        var value = total ?? Self()
        value.litres += (a + b) * dt / 7200
        value.km += (u + v) * dt / 7200
        value.seconds += dt
        total = value
    }
}

nonisolated struct FuelPrice: Codable, Sendable {
    let effective: Date
    let cadPerLitre: Double
}

@MainActor
struct FuelSummary {
    var missingFuel = "No fuel readings recorded."
    let start: Date
    private let end: Date
    private let vehicle: UUID
    private let simulated: Bool
    private var seen = Set<UUID>()
    private var amounts: [(date: Date, litres: Double)] = []
    private(set) var km: Double?
    private(set) var litres: Double?
    private(set) var fuelKM = 0.0
    private(set) var partial = false
    private(set) var distancePartial = false
    var count: Int { seen.count }
    var fuelCount: Int { amounts.count }
    var firstFuelDate: Date? { amounts.map(\.date).min() }
    var per100: Double? {
        guard let litres, fuelKM >= 1 else { return nil }
        return litres * 100 / fuelKM
    }

    init(trip: Trip) {
        start = trip.start
        end = trip.endTime
        vehicle = trip.vehicleID
        simulated = trip.simulated
        if trip.diagnostics?.fuelRateAdvertised == false {
            missingFuel = "Your car didn’t share its fuel use on this drive. We can still show distance."
        } else if trip.diagnostics?.fuelRateAdvertised == true {
            missingFuel = "There weren’t enough fuel readings close together to estimate litres used."
        }
        add(trip)
    }

    init(vehicle: UUID, simulated: Bool, now: Date = .now, calendar: Calendar = .current) {
        self.vehicle = vehicle
        self.simulated = simulated
        start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
        end = now
    }

    mutating func include(_ trip: Trip) {
        guard vehicle != TripMonitor.personalID, trip.vehicleID == vehicle, trip.simulated == simulated,
              trip.finished, trip.hasOBD, trip.start >= start, trip.endTime <= end, trip.duration > 0,
              trip.role != .passenger, trip.role != .transit else { return }
        add(trip)
    }

    private mutating func add(_ trip: Trip) {
        guard seen.insert(trip.id).inserted else { return }
        if trip.speedSeconds > 0, trip.estimatedDistance.isFinite, trip.estimatedDistance >= 0 {
            km = (km ?? 0) + trip.estimatedDistance
        } else {
            distancePartial = true
        }
        if trip.partial || trip.speedSeconds + 0.001 < trip.duration { distancePartial = true }
        guard let fuel = trip.fuel, fuel.seconds.isFinite, fuel.seconds > 0,
              fuel.seconds <= trip.duration + 0.001, fuel.litres.isFinite, fuel.litres >= 0,
              fuel.km.isFinite, fuel.km >= 0 else {
            partial = true
            return
        }
        if trip.partial || fuel.seconds + 0.001 < trip.duration { partial = true }
        litres = (litres ?? 0) + fuel.litres
        fuelKM += fuel.km
        amounts.append((trip.start, fuel.litres))
    }

    /// Never report a subtotal when some sampled litres have no applicable price.
    func cost(prices: [FuelPrice], regional: Bool = false) -> Double? {
        guard !amounts.isEmpty else { return nil }
        let sorted = prices.sorted { $0.effective > $1.effective }
        var cost = 0.0
        for amount in amounts {
            guard let price = sorted.first(where: { $0.effective <= amount.date }),
                  !regional || amount.date.timeIntervalSince(price.effective) <= 8 * 86400,
                  price.cadPerLitre.isFinite, price.cadPerLitre > 0 else { return nil }
            cost += price.cadPerLitre * amount.litres
        }
        return cost.isFinite ? cost : nil
    }
}
