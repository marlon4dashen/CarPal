import Foundation
import CoreLocation

enum TravelRole: String, CaseIterable, Codable {
    case unknown = "Unconfirmed", driver = "Driver", passenger = "Passenger", transit = "Transit"
}

enum TravelActivity { case automotive, walking, stationary, other }

// Only aggregates survive a checkpoint unless route storage is separately enabled.
struct PhoneTrack: Codable {
    var time: Date
    var speed: Double // km/h
    var peak: Double
    var distance = 0.0
    var seconds = 0.0
    var stationary: Date?
    var walking: Date?
    var gap = false

    mutating func observe(at date: Date, kmh: Double, onFoot: Bool) {
        let dt = date.timeIntervalSince(time)
        guard dt > 0 else { return }
        if dt > 45 {
            gap = true
            stationary = nil
            walking = nil
        } else if !onFoot {
            distance += (speed + kmh) * dt / 7200
            seconds += dt
        }
        time = date
        speed = kmh
        if !onFoot { peak = max(peak, kmh) }
        if onFoot || kmh < 3 {
            stationary = stationary ?? date
            walking = onFoot ? (walking ?? date) : nil
        } else {
            stationary = nil
            walking = nil
        }
    }
}

extension Trip {
    var latestEvidence: Date { max(last.time, phone?.time ?? last.time) }
    var endTime: Date { estimatedEnd ?? latestEvidence }
    var usesGPS: Bool { (phone?.seconds ?? 0) > observedSeconds }
    var estimatedDistance: Double { usesGPS ? phone?.distance ?? 0 : distance }
    var speedSeconds: Double { usesGPS ? phone?.seconds ?? 0 : observedSeconds }
    var hasOBD: Bool { !stats.isEmpty || codeChecks > 0 }
    var identity: String { hasOBD ? name : "Phone trip • Vehicle unverified" }
    var coverageSummary: String {
        guard hasOBD else { return "Phone only • No vehicle diagnostics" }
        let percent = duration > 0 ? min(100, Int(100 * observedSeconds / duration)) : 0
        return "OBD speed coverage \(percent)% • \(codeChecks) code checks"
    }
    var observations: [String] {
        var lines = [String]()
        for (key, label, unit) in [("coolantTemperature","Coolant","°C"), ("controlModuleVoltage","Module voltage","V"),
                                    ("engineRPM","Engine speed","rpm"), ("engineLoad","Load","%")] {
            guard let stat = stats[key] else { continue }
            let range = stat.minimum == stat.peak ? String(format: "%.1f", stat.peak) :
                String(format: "%.1f–%.1f", stat.minimum, stat.peak)
            lines.append("\(label)  \(range) \(unit) · \(stat.count) samples")
        }
        return lines
    }
}

extension TripSession {
    mutating func locate(_ fix: CLLocation, now: Date, activity: TravelActivity,
                         vehicle: UUID, name: String, storeRoute: Bool, background: Bool? = nil,
                         zone: TimeZone = .current) {
        guard (0...20).contains(now.timeIntervalSince(fix.timestamp)),
              (0...40).contains(fix.horizontalAccuracy), CLLocationCoordinate2DIsValid(fix.coordinate),
              (0...75).contains(fix.speed), fix.speedAccuracy <= 5 else {
            if active?.vehicleID == vehicle, storeRoute, activity != .walking {
                active?.appendLocation(fix, now: now, duringPause: true)
            }
            return
        }
        let kmh = fix.speed * 3.6
        let onFoot = activity == .walking && kmh < 9
        if active == nil {
            guard activity != .walking, activity != .other,
                  kmh >= (activity == .automotive ? 10 : 30) else { phoneCandidate = nil; return }
            guard let first = phoneCandidate, first.vehicle == vehicle,
                  fix.timestamp.timeIntervalSince(first.fix.timestamp) <= 35 else {
                phoneCandidate = (vehicle, fix, background, zone)
                return
            }
            guard fix.timestamp.timeIntervalSince(first.fix.timestamp) >= 5,
                  fix.distance(from: first.fix) >= 25 else { return }
            let start = first.fix.timestamp
            var trip = Trip(id: UUID(), vehicleID: vehicle, name: name, simulated: false, start: start,
                            last: TripFrame(time: start, values: [:]))
            trip.clock = TripClock(version: 1, departure: .init(start, in: first.zone))
            trip.phone = PhoneTrack(time: start, speed: first.fix.speed * 3.6, peak: first.fix.speed * 3.6)
            // Neither fix had an active trip when delivered.
            let backgroundCount = (first.background == true ? 1 : 0) + (background == true ? 1 : 0)
            trip.diagnostics = TripDiagnostics(fixes: 2, backgroundFixes: backgroundCount)
            if storeRoute { trip.appendLocation(first.fix, now: first.fix.timestamp) }
            active = trip
            candidate = nil
        }
        phoneCandidate = nil
        guard var trip = active, !trip.simulated, trip.vehicleID == vehicle,
              fix.timestamp >= trip.start, fix.timestamp > (trip.phone?.time ?? .distantPast) else { return }
        if trip.phone == nil {
            trip.phone = PhoneTrack(time: fix.timestamp, speed: kmh, peak: kmh)
        } else {
            trip.phone?.observe(at: fix.timestamp, kmh: kmh, onFoot: onFoot)
        }
        let reading = TripClock.Reading(fix.timestamp, in: zone)
        trip.clock?.phone = reading
        if trip.phone?.stationary == fix.timestamp {
            trip.clock?.stationary = reading
        } else if trip.phone?.stationary == nil {
            trip.clock?.stationary = nil
        }
        if storeRoute && !onFoot { trip.appendLocation(fix, now: now) }
        active = trip
    }

    // A short stop, even with zero RPM, can be a traffic light. Require continuing
    // GPS evidence, and never override recent moving or running vehicle telemetry.
    mutating func phoneDeadline(at now: Date) -> Trip? {
        guard let trip = active, let track = trip.phone else { return nil }
        if let stop = track.stationary, now.timeIntervalSince(track.time) <= 45 {
            let elapsed = track.time.timeIntervalSince(stop)
            let exited = track.walking.map { track.time.timeIntervalSince($0) >= 20 } ?? false
            let recent = trip.hasOBD && now.timeIntervalSince(trip.last.time) < sampleLimit
            let running = recent && ((trip.last.speed ?? 0) > 0 || (trip.last.rpm ?? 0) > 0)
            if !running && (exited || elapsed >= 300 || (trip.shutdownCandidate == true && !recent && elapsed >= 75)) {
                active?.estimatedEnd = max(stop, trip.last.time)
                active?.partial = track.gap
                active?.interrupted = false
                return close(reason: .phoneStop)
            }
        }
        if now.timeIntervalSince(trip.latestEvidence) >= interruptionLimit {
            return close(reason: .readingsLost)
        }
        return nil
    }
}
