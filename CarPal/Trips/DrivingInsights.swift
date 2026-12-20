import Foundation

/// Weekly, read-only rollup. Retain counts and first/last sightings, never routes.
@MainActor
struct DrivingInsights {
    struct Profile {
        private(set) var count = 0
        private(set) var seconds = 0.0
        private var distance = 0.0
        private var hasDistance = true
        var km: Double? { count > 0 && hasDistance ? distance : nil }
        private(set) var shortCount = 0
        private(set) var stopsCount = 0
        private(set) var beforeCount = 0
        private(set) var beforeSeconds = 0.0
        private(set) var duringSeconds = 0.0

        fileprivate mutating func add(_ trip: Trip) {
            count += 1
            seconds += trip.duration
            if trip.duration < 600 { shortCount += 1 }
            if trip.speedSeconds >= trip.duration * 0.9, trip.estimatedDistance.isFinite,
               trip.estimatedDistance >= 0 {
                distance += trip.estimatedDistance
            } else {
                hasDistance = false
            }

            // Never bridge a gap or extrapolate across thinned chart frames.
            let frames = trip.frames
            guard trip.strideSize == 1, !trip.interrupted, frames.count >= 4,
                  let first = frames.first, first.time == trip.start,
                  let last = frames.last, last.time <= trip.endTime,
                  last.time.timeIntervalSince(first.time) >= trip.duration * 0.9,
                  frames.allSatisfy({ frame in
                      guard let speed = frame.speed, let rpm = frame.rpm else { return false }
                      return speed.isFinite && speed >= 0 && rpm.isFinite && rpm >= 0
                  }),
                  let moving = frames.firstIndex(where: { ($0.speed ?? 0) > 0 }),
                  let final = frames.lastIndex(where: { ($0.speed ?? 0) > 0 }),
                  moving < final else { return }

            var before = 0.0
            var during = 0.0
            for i in 1..<frames.count {
                let a = frames[i - 1], b = frames[i]
                let dt = b.time.timeIntervalSince(a.time)
                guard dt > 0 && dt <= 10 else { return }
                guard a.speed == 0, b.speed == 0, (a.rpm ?? 0) > 0, (b.rpm ?? 0) > 0 else { continue }
                if i < moving { before += dt }
                if i > moving && i < final { during += dt }
            }
            stopsCount += 1
            duringSeconds += during
            if moving >= 2 && !trip.partial {
                beforeCount += 1
                beforeSeconds += before
            }
        }
    }

    struct Warning {
        let code: String
        let state: String
        var count: Int
        var first: Date
        var last: Date
    }

    let anchor: Date
    let start: Date
    let priorStart: Date
    private let vehicle: UUID
    private let simulated: Bool
    private var seen = Set<UUID>()
    private(set) var current = Profile()
    private(set) var prior = Profile()
    private(set) var checked = 0
    private var sightings = [String: Warning]()
    var canCompare: Bool { current.count >= 5 && prior.count >= 5 }
    var warnings: [Warning] {
        sightings.values.filter { $0.count >= 2 }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            if $0.last != $1.last { return $0.last > $1.last }
            return ($0.code, $0.state) < ($1.code, $1.state)
        }
    }

    init(vehicle: UUID, simulated: Bool, now: Date = .now, calendar: Calendar = .current) {
        self.vehicle = vehicle
        self.simulated = simulated
        anchor = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
        start = calendar.date(byAdding: .day, value: -30, to: anchor)!
        priorStart = calendar.date(byAdding: .day, value: -30, to: start)!
    }

    /// Returns true for a driver trip in the current window, suitable for route analysis.
    @discardableResult
    mutating func include(_ trip: Trip) -> Bool {
        guard vehicle != TripMonitor.personalID, trip.vehicleID == vehicle, trip.simulated == simulated,
              trip.finished, trip.hasOBD, trip.duration > 0, trip.endTime <= anchor,
              trip.start >= priorStart, trip.start < anchor,
              trip.role != .passenger, trip.role != .transit,
              seen.insert(trip.id).inserted else { return false }
        if trip.start >= start && trip.codeChecks > 0 { recordWarnings(trip) }
        guard trip.role == .driver else { return false }
        if trip.start < start {
            prior.add(trip)
            return false
        }
        current.add(trip)
        return true
    }

    private mutating func recordWarnings(_ trip: Trip) {
        checked += 1
        var counted = Set<String>()
        for event in trip.events where event.time >= trip.start && event.time <= trip.endTime {
            // Trip.recordCodes stores the code and state before a free-form description.
            let parts = event.evidence.components(separatedBy: " — ")
            guard parts.count >= 2 else { continue }
            let key = parts[0]
            let fields = key.components(separatedBy: " · ")
            guard fields.count == 2, fields[0].utf8.count == 5,
                  fields[0].range(of: "^[PCBU][0-3][0-9A-F]{3}$", options: .regularExpression) != nil,
                  fields[0] != "P0000",
                  DiagnosticCodeState.allCases.contains(where: { $0.title == fields[1] }) else { continue }
            var warning = sightings[key] ?? Warning(code: fields[0], state: fields[1], count: 0,
                                                   first: event.time, last: event.time)
            if counted.insert(key).inserted { warning.count += 1 }
            warning.first = min(warning.first, event.time)
            warning.last = max(warning.last, event.time)
            sightings[key] = warning
        }
    }
}
