import Foundation
import MapKit

/// Ephemeral sketches of one vehicle's eligible driver trips in the current window.
struct RepeatedRoute {
    private struct Path {
        let distance: Double
        let points: [MKMapPoint]

        init?(_ trip: Trip) {
            guard trip.finished, !trip.partial, trip.duration >= 60,
                  trip.speedSeconds >= 0.9 * trip.duration,
                  let fixes = trip.route, fixes.count >= 12,
                  let first = fixes.first, let last = fixes.last,
                  (0...20).contains(first.time.timeIntervalSince(trip.start)),
                  (0...20).contains(trip.endTime.timeIntervalSince(last.time)),
                  fixes.allSatisfy({ CLLocationCoordinate2DIsValid($0.coordinate) }) else { return nil }
            let path = fixes.map { MKMapPoint($0.coordinate) }
            guard path[0].distance(to: path[path.count - 1]) >= 700 else { return nil }
            var metres = [0.0]
            var total = 0.0
            for i in 1..<path.count {
                let dt = fixes[i].time.timeIntervalSince(fixes[i - 1].time)
                let step = path[i - 1].distance(to: path[i])
                guard dt > 0, dt <= 60, step > 0, step <= 250, step / dt <= 55 else { return nil }
                total += step
                metres.append(total)
            }
            guard total >= 1000, abs(trip.estimatedDistance * 1000 - total) <= 0.15 * total else { return nil }
            distance = total
            // Compare in travel order at equal distance intervals regardless of speed.
            var samples = [path[0]]
            var index = 1
            for i in 1..<64 {
                let target = total * Double(i) / 64
                while metres[index] < target { index += 1 }
                let fraction = (target - metres[index - 1]) / (metres[index] - metres[index - 1])
                let a = path[index - 1], b = path[index]
                samples.append(MKMapPoint(x: a.x + (b.x - a.x) * fraction, y: a.y + (b.y - a.y) * fraction))
            }
            points = samples + [path[path.count - 1]]
        }

        func matches(_ other: Path) -> Bool {
            abs(distance - other.distance) <= 0.08 * min(distance, other.distance)
                && zip(points, other.points).allSatisfy { $0.distance(to: $1) <= 100 }
        }
    }

    private struct Group {
        let path: Path
        var durations: [Date: [Double]] = [:]
    }
    private var groups = [Group]()
    private let calendar: Calendar

    init(calendar: Calendar = .current) { self.calendar = calendar }

    mutating func include(_ trip: Trip) {
        guard let path = Path(trip) else { return }
        let indices = groups.indices.filter { groups[$0].path.matches(path) }
        guard indices.count <= 1 else { return }
        if indices.isEmpty { groups.append(Group(path: path)) }
        let day = calendar.startOfDay(for: trip.start)
        groups[indices.first ?? (groups.count - 1)].durations[day, default: []].append(trip.duration)
    }

    /// One vote per day. Avoid picking between equally frequent journeys.
    var result: (days: Int, medianMinutes: Int, km: Double)? {
        guard let best = groups.max(by: { $0.durations.count < $1.durations.count }),
              best.durations.count >= 3,
              groups.filter({ $0.durations.count == best.durations.count }).count == 1 else { return nil }
        func median(_ values: [Double]) -> Double {
            let sorted = values.sorted()
            return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
        }
        let typical = median(best.durations.values.map(median))
        return (best.durations.count, Int((typical / 60).rounded()), best.path.distance / 1000)
    }
}
