import Foundation

/// Keeps one value per drive and sensor, independent of sampling frequency.
@MainActor
struct DriveBaseline {
    struct Comparison {
        let key: String
        let current: Double
        let usual: Double?
        let count: Int
    }

    private enum Band: String, CaseIterable {
        case low = "Below 40 km/h", medium = "40 to under 80 km/h", high = "80 km/h or more"

        static func matching(_ frame: TripFrame) -> Band? {
            guard let rpm = frame.rpm, rpm.isFinite, rpm > 0,
                  let speed = frame.speed, speed.isFinite, speed > 0,
                  let coolant = frame.values["coolantTemperature"], coolant.isFinite, coolant >= 70 else { return nil }
            return speed < 40 ? .low : speed < 80 ? .medium : .high
        }
    }

    private static let keys = ["coolantTemperature", "controlModuleVoltage", "engineLoad",
                               "shortTermFuelTrim", "longTermFuelTrim"]
    private let vehicle: UUID
    private let simulated: Bool
    private let start: Date
    private let cutoff: Date
    private var seen: Set<UUID>
    private var band: Band?
    private var current = [String: Double]()
    private var history = [String: [Double]]()

    var context: String? {
        band.map { "Warm engine · Moving · " + $0.rawValue }
    }

    init(trip: Trip, days: Int) {
        vehicle = trip.vehicleID
        simulated = trip.simulated
        start = trip.start
        cutoff = start.addingTimeInterval(-Double(days) * 86400)
        seen = [trip.id]
        guard Self.eligible(trip) else { return }
        let counts = trip.frames.reduce(into: [Band: Int]()) { result, frame in
            if let match = Band.matching(frame) { result[match, default: 0] += 1 }
        }
        guard let dominant = Band.allCases.max(by: { counts[$0, default: 0] < counts[$1, default: 0] }),
              counts[dominant, default: 0] >= 4 else { return }
        current = Self.values(trip, band: dominant)
        if !current.isEmpty { band = dominant }
    }

    mutating func include(_ prior: Trip) {
        guard let band, prior.vehicleID == vehicle, prior.simulated == simulated,
              prior.start >= cutoff, prior.start < start, prior.endTime <= start,
              !seen.contains(prior.id), Self.eligible(prior) else { return }
        seen.insert(prior.id)
        for (key, value) in Self.values(prior, band: band) where current[key] != nil {
            history[key, default: []].append(value)
        }
    }

    var comparisons: [Comparison] {
        Self.keys.compactMap { key in
            guard let value = current[key] else { return nil }
            let observations = history[key] ?? []
            return Comparison(key: key, current: value,
                              usual: observations.count >= 3 ? Self.median(observations) : nil,
                              count: observations.count)
        }
    }

    private static func eligible(_ trip: Trip) -> Bool {
        guard trip.finished, trip.hasOBD, trip.vehicleID != TripMonitor.personalID,
              trip.role != .passenger, trip.role != .transit, trip.duration >= 60 else { return false }
        var previous = Date.distantPast
        for frame in trip.frames {
            guard frame.time >= trip.start, frame.time <= trip.endTime, frame.time > previous else { return false }
            previous = frame.time
        }
        return true
    }

    private static func values(_ trip: Trip, band: Band) -> [String: Double] {
        let matched = trip.frames.filter { Band.matching($0) == band }
        var result = [String: Double]()
        for key in keys where (trip.coverageFraction(for: key) ?? 0) >= 0.5 {
            let values = matched.compactMap { $0.values[key] }.filter(\.isFinite)
            if values.count >= 4 { result[key] = median(values) }
        }
        return result
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2)
            ? sorted[middle - 1] / 2 + sorted[middle] / 2
            : sorted[middle]
    }
}
