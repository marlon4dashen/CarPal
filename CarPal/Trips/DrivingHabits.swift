import Foundation
import CoreLocation

struct DrivingHabits: Codable {
    enum Kind: String, Codable, CaseIterable {
        case slowdown = "Rapid slowdown"
        case acceleration = "Quick acceleration"
        case stop = "Long stop"
        var icon: String {
            switch self {
            case .slowdown: "arrow.down.right.circle"
            case .acceleration: "arrow.up.right.circle"
            case .stop: "pause.circle"
            }
        }
    }
    struct Event: Codable, Identifiable {
        let kind: Kind
        let time: Date
        var fromSpeed: Double?
        var toSpeed: Double?
        var seconds: Double?
        // Keep the threshold crossing as the stable identity of a saved event.
        var stopStart: Date?
        var displayTime: Date { stopStart ?? time }
        var stopEnd: Date? {
            guard let stopStart, let seconds else { return nil }
            return stopStart.addingTimeInterval(seconds)
        }
        var id: Date { time }
        struct Location {
            let point: RoutePoint
            var estimated = false
        }

        func nearby(_ points: [RoutePoint]) -> RoutePoint? { location(in: points)?.point }

        func location(in points: [RoutePoint]) -> Location? {
            if let stopStart, let stopEnd {
                if let fix = points.first(where: { $0.time >= stopStart && $0.time <= stopEnd }) {
                    return Location(point: fix)
                }
                guard let before = points.last(where: { $0.time < stopStart }) else { return nil }
                let age = stopStart.timeIntervalSince(before.time)
                if age <= 3 { return Location(point: before) }
                // Route filtering can drop stationary fixes. Require both edges
                // of the stop to place the car in the same small area.
                guard age <= 12, let after = points.first(where: { $0.time > stopEnd }),
                      after.time.timeIntervalSince(stopEnd) <= 12,
                      CLLocation(latitude: before.latitude, longitude: before.longitude)
                        .distance(from: CLLocation(latitude: after.latitude, longitude: after.longitude)) <= 30
                else { return nil }
                return Location(point: before, estimated: true)
            }
            let point = points.min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
            guard let point, abs(point.time.timeIntervalSince(time)) <= 3 else { return nil }
            return Location(point: point)
        }
    }
    var events = [Event]()
    var seconds = 0.0
    var hasRPM = false
    private var stopped = 0.0
    private var previousKind: Kind?

    struct Criteria {
        let maxInterval, acceleration, speedDelta, stopSeconds: Double
        static let standard = Self(maxInterval: 5, acceleration: 3, speedDelta: 12, stopSeconds: 120)
        #if DEBUG
        static let preview = Self(maxInterval: 12, acceleration: 0.5, speedDelta: 5, stopSeconds: 15)
        #endif
    }

    // Process full-resolution readings before chart compaction.
    mutating func observe(_ a: TripFrame, _ b: TripFrame, interrupted: Bool, criteria: Criteria = .standard) {
        let dt = b.time.timeIntervalSince(a.time)
        guard !interrupted, (0.5...criteria.maxInterval).contains(dt), let u = a.speed, let v = b.speed,
              (0...255).contains(u), (0...255).contains(v) else {
            stopped = 0
            previousKind = nil
            return
        }
        let change = (v - u) / (3.6 * dt)
        guard abs(change) <= 10 else { stopped = 0; previousKind = nil; return }
        seconds += dt
        let validRPM = (0...16383.75).contains(a.rpm ?? -1) && (0...16383.75).contains(b.rpm ?? -1)
        if validRPM { hasRPM = true }
        if validRPM, u == 0, v == 0, (a.rpm ?? 0) > 0, (b.rpm ?? 0) > 0 {
            stopped += dt
        } else { stopped = 0 }
        var kind: Kind?
        if stopped >= criteria.stopSeconds { kind = .stop }
        if abs(change) >= criteria.acceleration, abs(v - u) >= criteria.speedDelta {
            kind = change > 0 ? .acceleration : .slowdown
        }
        if let kind, previousKind != kind {
            events.append(Event(kind: kind, time: b.time, fromSpeed: u, toSpeed: v,
                                seconds: kind == .stop ? stopped : dt,
                                stopStart: kind == .stop ? b.time.addingTimeInterval(-stopped) : nil))
        } else if let kind, let last = events.indices.last, events[last].kind == kind, events[last].seconds != nil {
            events[last].toSpeed = v
            events[last].seconds? += dt
        }
        previousKind = kind
    }
}

extension Trip {
    /// Prefer the full-resolution result, including an intentionally empty one.
    /// A legacy replay never changes the saved trip or synthesizes missing samples.
    var resolvedHabits: DrivingHabits? {
        habits ?? replaySavedHabits()
    }

    // Reconstruct missing stop boundaries only for a matching saved event.
    // Weekly counts and the persisted full-resolution record stay untouched.
    var reportHabits: DrivingHabits? {
        guard var saved = habits else { return replaySavedHabits() }
        guard saved.events.contains(where: { $0.kind == .stop && $0.stopStart == nil }),
              let replay = replaySavedHabits() else { return saved }
        for i in saved.events.indices {
            let event = saved.events[i]
            guard event.kind == .stop, event.stopStart == nil,
                  let match = replay.events.first(where: { $0.kind == .stop && $0.time == event.time }),
                  event.seconds == nil || event.seconds == match.seconds else { continue }
            saved.events[i] = match
        }
        return saved
    }

    /// Use the same per-interval rules as live capture, without replacing live results.
    func replaySavedHabits(criteria: DrivingHabits.Criteria = .standard) -> DrivingHabits? {
        guard finished, hasOBD, duration > 0 else { return nil }
        var result = DrivingHabits()
        let cutoff = endTime
        for (previous, frame) in zip(frames, frames.dropFirst()) {
            guard frame.time > previous.time else { return nil }
            guard previous.time >= start, frame.time <= cutoff else { continue }
            result.observe(previous, frame, interrupted: previous.recordingSegment != frame.recordingSegment, criteria: criteria)
        }
        return result.seconds > 0 ? result : nil
    }
}

struct HabitWeek {
    var replayed = 0
    var drives = 0
    var rpmDrives = 0
    var counts = [DrivingHabits.Kind: Int]()
    var total: Int { counts.values.reduce(0, +) }
    mutating func include(_ trip: Trip, from: Date, until: Date) {
        guard trip.start >= from, trip.endTime <= until, trip.finished, trip.role == .driver,
              let habits = trip.resolvedHabits, habits.seconds > 0 else { return }
        if trip.habits == nil { replayed += 1 }
        drives += 1
        if habits.hasRPM { rpmDrives += 1 }
        for event in habits.events { counts[event.kind, default: 0] += 1 }
    }
}
