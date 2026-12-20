import Foundation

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
        var id: Date { time }
        func nearby(_ points: [RoutePoint]) -> RoutePoint? {
            let point = points.min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
            guard let point, abs(point.time.timeIntervalSince(time)) <= 3 else { return nil }
            return point
        }
    }
    var events = [Event]()
    var seconds = 0.0
    var hasRPM = false
    private var stopped = 0.0
    private var previousKind: Kind?

    // Process full-resolution readings before chart compaction.
    mutating func observe(_ a: TripFrame, _ b: TripFrame, interrupted: Bool) {
        let dt = b.time.timeIntervalSince(a.time)
        guard !interrupted, (0.5...5).contains(dt), let u = a.speed, let v = b.speed,
              (0...255).contains(u), (0...255).contains(v) else {
            stopped = 0
            previousKind = nil
            return
        }
        let change = (v - u) / (3.6 * dt)
        guard abs(change) <= 10 else { stopped = 0; previousKind = nil; return }
        seconds += dt
        if a.rpm != nil && b.rpm != nil { hasRPM = true }
        if u == 0, v == 0, (a.rpm ?? 0) > 0, (b.rpm ?? 0) > 0 {
            stopped += dt
        } else { stopped = 0 }
        var kind: Kind?
        if stopped >= 120 { kind = .stop }
        if abs(change) >= 3, abs(v - u) >= 12 {
            kind = change > 0 ? .acceleration : .slowdown
        }
        if let kind, previousKind != kind {
            events.append(Event(kind: kind, time: b.time))
        }
        previousKind = kind
    }
}

struct HabitWeek {
    var drives = 0
    var rpmDrives = 0
    var counts = [DrivingHabits.Kind: Int]()
    var total: Int { counts.values.reduce(0, +) }
    mutating func include(_ trip: Trip, from: Date, until: Date) {
        guard trip.start >= from, trip.endTime <= until, trip.finished, trip.role == .driver,
              let habits = trip.habits, habits.seconds > 0 else { return }
        drives += 1
        if habits.hasRPM { rpmDrives += 1 }
        for event in habits.events { counts[event.kind, default: 0] += 1 }
    }
}
