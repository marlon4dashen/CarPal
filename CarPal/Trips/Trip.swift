import Foundation
import CoreLocation

struct TripFrame: Codable {
    let time: Date
    let values: [String: Double]
    // One auxiliary PID is scheduled per sweep. Keep the slot even on failure.
    var scheduledExtra: String?
    var rotationWidth: Int?
    // Keep recording boundaries even when intermediate chart points are dropped.
    var recordingSegment: Int?
    var fuelObservation: FuelObservation?
    var speed: Double? { values["vehicleSpeed"] }
    var rpm: Double? { values["engineRPM"] }
}

struct TripEvent: Codable, Identifiable {
    var id = UUID()
    let time: Date
    var region: NX300VehicleRegion?
    var evidence: String
    var action: String
    var duration: Double = 0
    var severity = "Warning"
}

struct TripStat: Codable {
    var count = 0
    var sum = 0.0
    var peak = -Double.greatestFiniteMagnitude
    var minimum = Double.greatestFiniteMagnitude
    var covered: TimeInterval?
    var scheduledReads: Int?
    var lastCycle: Int?
    var lastSample: Date?
    var lastWidth: Int?

    mutating func schedule(at time: Date, cycle: Int, width: Int, value: Double?) {
        // Pre-upgrade totals counted only adjacent sweeps. Reconstruct mixed trips.
        if scheduledReads == nil && count > 0 { covered = nil }
        scheduledReads = (scheduledReads ?? 0) + 1
        defer {
            lastCycle = cycle
            lastSample = value == nil ? nil : time
            lastWidth = width
        }
        guard let value else { return }
        var interval = 0.0
        if let lastCycle, let lastSample, lastWidth == width, cycle - lastCycle == width {
            let delta = time.timeIntervalSince(lastSample)
            if delta > 0 && delta <= Trip.rotationWindow(width) { interval = delta }
        }
        add(value, interval: interval)
    }

    mutating func add(_ value: Double, interval: TimeInterval) {
        // A resumed legacy trip still needs reconstruction for its earlier samples.
        if count == 0 || covered != nil { covered = (covered ?? 0) + interval }
        count += 1
        sum += value
        peak = max(value, peak)
        minimum = min(value, minimum)
    }
}

struct TripClock: Codable {
    struct Reading: Codable {
        let zone: String
        let offsetSeconds: Int

        init(_ date: Date, in zone: TimeZone) {
            self.zone = zone.identifier
            offsetSeconds = zone.secondsFromGMT(for: date)
        }
    }

    let version: Int
    let departure: Reading?
    var adapter: Reading?
    var phone: Reading?
    var stationary: Reading?
}

struct Trip: Codable, Identifiable {
    static let sampleWindow: TimeInterval = 25
    static let rotatingSignals: Set<String> = ["controlModuleVoltage", "engineLoad", "shortTermFuelTrim", "longTermFuelTrim", "throttlePosition"]
    static func rotationWindow(_ width: Int) -> TimeInterval {
        // Allow up to the six-second sweep budget plus four seconds of sleep per slot.
        max(sampleWindow, 10 * Double(width))
    }
    let id: UUID
    let vehicleID: UUID
    let name: String
    let simulated: Bool
    let start: Date
    var last: TripFrame
    var clock: TripClock?

    // Match the evidence selected by endTime, even after delayed confirmation.
    var arrivalClock: TripClock.Reading? {
        if endTime == last.time { return clock?.adapter ?? (phone?.time == endTime ? clock?.phone : nil) }
        if endTime == phone?.stationary { return clock?.stationary }
        return endTime == phone?.time ? clock?.phone : nil
    }

    enum RouteStatus: String, Codable { case disabled, permissionNeeded, collecting }
    var phone: PhoneTrack?
    var estimatedEnd: Date?
    var role: TravelRole?
    var diagnostics: TripDiagnostics?
    var routeStatus: RouteStatus?
    var stationarySince: Date?
    var shutdownCandidate: Bool?
    var route: [RoutePoint]?
    var frames = [TripFrame]()
    var fuel: FuelTotals?
    var evidence: TripEvidenceSummary?
    var preDeparture: DepartureEvidence?
    var reportedFuelType: UInt8?
    var lastTank: TankReading?
    var attemptedFlow: Bool?
    var habits: DrivingHabits?
    var stats = [String: TripStat]()
    var events = [TripEvent]()
    var observedSeconds = 0.0
    var distance = 0.0
    enum EndReason: String, Codable {
        case phoneStop, confirmedStop, estimatedStop, readingsLost, monitoringDisabled, vehicleChanged
    }
    var endReason: EndReason?
    var continuousToLastReading: Bool {
        duration > 0 && speedSeconds >= duration - 0.5
    }
    var coverageNote: String? {
        if endReason == .phoneStop {
            return partial ? "Estimated stop • GPS coverage had gaps." : "Stop estimated from phone movement."
        }
        if endReason == .estimatedStop {
            return "End estimated from the last stationary reading before the adapter went silent." +
                (partial ? " Earlier gaps are excluded from distance and average speed." : "")
        }
        guard partial else { return nil }
        let reason: String
        switch endReason {
        case .readingsLost:
            return continuousToLastReading
                ? "End time uses the last reading. Speed coverage was continuous."
                : "End unconfirmed. Estimates exclude gaps between readings."
        case .monitoringDisabled: reason = "Automatic trip recording was turned off."
        case .vehicleChanged: reason = "The active vehicle changed."
        case .phoneStop, .confirmedStop, .estimatedStop: reason = "Monitoring resumed after a gap."
        case nil: reason = "Monitoring was incomplete."
        }
        return reason + " Distance and average speed cover recorded intervals only."
    }
    var partialBeforeLoss: Bool?
    var partial = false
    var finished = false
    var insight = ""
    var interrupted = false
    var codeStates = Set<String>()
    var readiness: TripReadiness?
    var codeChecks = 0
    var highSince: Date?
    var highCount = 0
    var heatEvent: Int?
    var strideSize = 1
    var count = 0
    var duration: TimeInterval { endTime.timeIntervalSince(start) }
    var average: Double? { speedSeconds > 0 ? estimatedDistance * 3600 / speedSeconds : nil }
    var overall: String {
        if !hasOBD { return "Travel recorded" }
        if !events.isEmpty || (readiness?.confirmed ?? 0) > 0 { return "Needs attention" }
        return status(.engine) == "No anomaly observed" ? "No anomaly observed" : "Limited evidence"
    }

    func status(_ region: NX300VehicleRegion) -> String {
        if events.contains(where: { $0.region == region }) { return "Warning" }
        switch region {
        case .engine:
            guard let temp = stats["coolantTemperature"] else {
                return stats["engineRPM"] == nil && codeChecks == 0 ? "Not monitored" : "Insufficient data"
            }
            return (coverageFraction(for: "coolantTemperature") ?? 0) >= 0.5 && temp.count >= 4 && duration >= 15 && temp.peak < 110 && temp.minimum > -40
                ? "No anomaly observed" : "Insufficient data"
        case .electrical: return stats["controlModuleVoltage"] == nil ? "Not monitored" : "Insufficient data"
        case .emissions: return codeChecks == 0 ? "Not monitored" : "Insufficient data"
        case .tires: return "Not monitored"
        }
    }

    mutating func interrupt() {
        evidence?.interrupt()
        interrupted = true
        partial = true
        highSince = nil
        highCount = 0
        heatEvent = nil
    }

    mutating func record(_ frame: TripFrame, background: Bool? = nil) {
        if habits == nil { habits = DrivingHabits() }
        habits?.observe(last, frame, interrupted: interrupted)
        if let observation = frame.fuelObservation {
            if let type = observation.type { reportedFuelType = type }
            if let raw = observation.tank {
                lastTank = TankReading(raw: raw, time: frame.time.addingTimeInterval(observation.tankDelay ?? 0))
            }
            if observation.outcome != nil { attemptedFlow = true }
        }
        let fuelBefore = fuel
        FuelTotals.integrate(previous: last, current: frame, interrupted: interrupted, into: &fuel)
        let tripStart = self.start
        if evidence == nil {
            evidence = TripEvidenceSummary()
            if count > 0 { evidence?.unknownSeconds = max(0, last.time.timeIntervalSince(tripStart)) }
        }
        evidence?.observe(previous: last, current: frame, start: tripStart, interrupted: interrupted,
                          acceptedFuelLitres: (fuel?.litres ?? 0) - (fuelBefore?.litres ?? 0),
                          acceptedFuelSeconds: (fuel?.seconds ?? 0) - (fuelBefore?.seconds ?? 0),
                          provisionalFuel: fuel?.provisional == true)
        let delta = frame.time.timeIntervalSince(last.time)
        if !simulated {
            if diagnostics == nil { diagnostics = TripDiagnostics() }
            let offset = frame.time.timeIntervalSince(start)
            diagnostics?.recordSweep(at: offset, background: background, interval: delta)
        }
        if !interrupted, let previous = last.speed, let current = frame.speed {
            distance += (previous + current) * delta / 7200
            observedSeconds += delta
        }
        if interrupted || delta > Self.sampleWindow {
            for key in Self.rotatingSignals where stats[key] != nil { stats[key]?.lastSample = nil }
        }
        if let extra = frame.scheduledExtra, let width = frame.rotationWidth, width > 0,
           stats[extra] != nil || frame.values[extra] != nil {
            stats[extra, default: TripStat()].schedule(at: frame.time, cycle: count, width: width, value: frame.values[extra])
        }
        for (key, value) in frame.values {
            if key == frame.scheduledExtra, (frame.rotationWidth ?? 0) > 0 { continue }
            let continuous = !interrupted && last.values[key] != nil && delta <= Self.sampleWindow
            stats[key, default: TripStat()].add(value, interval: continuous ? max(0, delta) : 0)
        }
        let segment = interrupted ? count : last.recordingSegment
        interrupted = false
        last = frame
        last.recordingSegment = segment
        if count % strideSize == 0 {
            frames.append(last)
            if frames.count >= 600 {
                frames = frames.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
                strideSize *= 2
            }
        }
        count += 1
        // Screening observation only. Use running-engine observations for this check.
        guard let temperature = frame.values["coolantTemperature"], temperature >= 110,
              (frame.rpm ?? 0) > 0 else {
            highSince = nil
            highCount = 0
            heatEvent = nil
            return
        }
        highCount += 1
        let since = highSince ?? frame.time
        highSince = since
        let seconds = frame.time.timeIntervalSince(since)
        guard highCount >= 3, seconds >= 10 else { return }
        if heatEvent == nil {
            heatEvent = events.count
            events.append(TripEvent(time: since, region: .engine,
                evidence: "Coolant stayed at or above 110 °C while running. Observed \(temperature) °C.",
                action: "Check the temperature gauge and review the readings with a technician. Limits vary by vehicle."))
        }
        if let heatEvent { events[heatEvent].duration = seconds }
    }

    mutating func recordCodes(_ codes: TroubleCodeReport, at time: Date) {
        var current = Set<String>()
        codeChecks += 1
        for state in DiagnosticCodeState.allCases {
            for code in codes.codes(for: state) {
                let key = "\(code.code) · \(state.title)"
                guard current.insert(key).inserted, !codeStates.contains(key) else { continue }
                events.append(TripEvent(time: time, region: ScanResult.region(for: key),
                    evidence: "\(key) — \(code.summary)",
                    action: "Review this stored code in Advanced Tools. It may predate the trip."))
            }
        }
        codeStates = current
    }

    mutating func finish(incomplete: Bool) {
        evidence?.finish()
        partial = partial || incomplete
        finished = true
        if let lastPoint = route?.last, lastPoint.time > endTime {
            let cutoff = endTime
            route?.removeAll { $0.time > cutoff }
        }
        if hasOBD && frames.last?.time != last.time { frames.append(last) }
        if !hasOBD {
            insight = "No verified adapter readings. This trip cannot assess vehicle health."
            return
        }
        events.sort { $0.time < $1.time }
        if events.isEmpty, let coolant = stats["coolantTemperature"], coolant.peak >= 110 {
            insight = "Coolant reached " + String(format: "%.1f °C", coolant.peak) + ". Too few consecutive running readings to confirm sustained heat. Review the temperature trend on your next drive."
            return
        }
        if let event = events.first {
            insight = event.evidence + " " + event.action
        } else if overall != "Limited evidence" {
            insight = "No sustained high coolant temperature observed in the available readings. Continue routine monitoring."
        } else if let coolant = stats["coolantTemperature"] {
            insight = String(format: "Peak sampled coolant temperature was %.1f °C. Coverage was too limited to assess the full drive. Compare with the next trip.", coolant.peak)
        } else if let voltage = stats["controlModuleVoltage"] {
            insight = String(format: "Module voltage ranged from %.1f to %.1f V. These samples cannot determine battery health.", voltage.minimum, voltage.peak)
        } else {
            insight = "Too little evidence to assess the vehicle. Check the adapter connection before your next drive."
        }
    }
}

struct TripSession {
    var active: Trip?
    var phoneCandidate: (vehicle: UUID, fix: CLLocation, background: Bool?, zone: TimeZone)?
    var candidate: (frame: TripFrame, background: Bool?, zone: TimeZone)?
    private(set) var stopped: Trip?
    private(set) var candidateVehicle: UUID?
    private(set) var candidateMock = false
    var stopDelay: TimeInterval = 180
    var interruptionLimit: TimeInterval = 300
    var sampleLimit: TimeInterval = Trip.sampleWindow

    var shutdownGrace: TimeInterval = 30
    var parkedGrace: TimeInterval = 75
    var lossDelay: TimeInterval {
        guard let active, active.shutdownCandidate == true else { return interruptionLimit }
        return min(interruptionLimit, active.last.rpm == 0 ? shutdownGrace : parkedGrace)
    }

    mutating func gap(at now: Date) -> Trip? {
        candidate = nil
        stopped = nil
        // Preserve prior coverage separately from terminal silence, including across relaunch.
        if let trip = active, !trip.interrupted { active?.partialBeforeLoss = trip.partial }
        active?.interrupt()
        if let trip = active, trip.phone != nil {
            guard now > trip.latestEvidence else { return nil }
            return phoneDeadline(at: now)
        }
        guard let last = active?.last.time, now.timeIntervalSince(last) >= lossDelay else { return nil }
        if active?.shutdownCandidate == true {
            let earlierGap = active?.partialBeforeLoss ?? true
            active?.partial = earlierGap
            active?.interrupted = false
            return close(reason: .estimatedStop)
        }
        return close(reason: .readingsLost)
    }

    mutating func close(reason: Trip.EndReason) -> Trip? {
        defer { phoneCandidate = nil; active = nil; candidate = nil; stopped = nil }
        active?.endReason = reason
        active?.finish(incomplete: reason != .phoneStop && reason != .confirmedStop && reason != .estimatedStop)
        return active
    }

    mutating func receive(_ frame: TripFrame, vehicle: UUID, name: String, simulated: Bool,
                          combustion: Bool, codes: TroubleCodeReport? = nil, background: Bool? = nil,
                          zone: TimeZone = .current) -> Trip? {
        if candidateVehicle != vehicle || candidateMock != simulated {
            candidate = nil
            candidateVehicle = vehicle
            candidateMock = simulated
        }
        if let prior = active {
            guard prior.vehicleID == vehicle, prior.simulated == simulated,
                  frame.time > prior.last.time else { return nil }
            if frame.time.timeIntervalSince(prior.last.time) > sampleLimit,
               let expired = gap(at: frame.time) {
                if (frame.speed ?? 0) > 0 { candidate = (frame, background, zone) }
                return expired
            }
        }
        guard frame.speed != nil || (active != nil && !frame.values.isEmpty) else { return gap(at: frame.time) }
        if active == nil {
            guard (frame.speed ?? 0) > 0 else { candidate = nil; return nil }
            guard let (first, firstBackground, firstZone) = candidate, frame.time > first.time,
                  frame.time.timeIntervalSince(first.time) <= sampleLimit else {
                candidate = (frame, background, zone)
                return nil
            }
            active = Trip(id: UUID(), vehicleID: vehicle, name: name, simulated: simulated,
                          start: first.time, last: first)
            active?.clock = TripClock(version: 1, departure: .init(first.time, in: firstZone))
            active?.record(first, background: firstBackground)
            candidate = nil
        }
        phoneCandidate = nil
        // Some combustion ECUs disappear before reporting zero RPM.
        let still = combustion && frame.speed == 0
        let since = active?.interrupted == true ? nil : active?.stationarySince
        active?.stationarySince = still ? (since ?? frame.time) : nil
        active?.shutdownCandidate = still && (frame.rpm == 0 || frame.time.timeIntervalSince(since ?? frame.time) >= 5)
        active?.clock?.adapter = .init(frame.time, in: zone)
        active?.record(frame, background: background)
        if let codes { active?.recordCodes(codes, at: frame.time) }
        if let phone = active?.phone, frame.time.timeIntervalSince(phone.time) < sampleLimit {
            stopped = nil
        } else if combustion && frame.speed == 0 && frame.rpm == 0 {
            // The debounce interval confirms the stop. Exclude it from driving statistics.
            if stopped == nil { stopped = active }
            if let stopped, frame.time.timeIntervalSince(stopped.last.time) >= stopDelay {
                active = stopped
                return close(reason: .confirmedStop)
            }
        } else {
            stopped = nil
        }
        return nil
    }
}
