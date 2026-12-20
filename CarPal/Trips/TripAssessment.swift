import Foundation

struct TripReadiness: Codable {
    var time: Date
    var completed: Int
    var total: Int
    var lightOn: Bool
    var confirmed: Int
    var checks: Int
}

struct TripAssessment {
    enum Confidence: String { case high = "High", moderate = "Moderate", low = "Low", unknown = "Unrated" }
    let region: NX300VehicleRegion
    let warning: Bool
    let title: String
    let message: String
    let coverage: String
    let confidence: Confidence
    let basis: String
    let fraction: Double?
}

extension Trip {
    mutating func observeReadiness(_ report: ReadinessReport, at time: Date) {
        guard !finished, time >= start, time > (readiness?.time ?? .distantPast) else { return }
        if report.isMILOn && readiness?.lightOn != true {
            events.append(TripEvent(time: time, region: .emissions,
                evidence: "The car reported that the check engine light was on.",
                action: "Review the fault codes with a technician. The light alone cannot identify the cause."))
        }
        readiness = TripReadiness(time: time, completed: report.completedMonitorCount,
            total: report.monitors.count, lightOn: report.isMILOn,
            confirmed: report.confirmedDTCCount, checks: (readiness?.checks ?? 0) + 1)
    }

    // Older versions stored zero even when every turn of a rotating sensor succeeded.
    // Require repeated evidence of a schedule before overriding an old aggregate.
    private func historicalStride(for key: String, stat: TripStat) -> Int? {
        guard Self.rotatingSignals.contains(key), stat.scheduledReads == nil,
              strideSize == 1, frames.count == count, stat.count >= 4 else { return nil }
        let indices = frames.indices.filter { frames[$0].values[key] != nil }
        guard indices.count == stat.count else { return nil }
        let gaps = zip(indices, indices.dropFirst()).map { $1 - $0 }
        let votes = Dictionary(grouping: gaps, by: { $0 })
        guard let step = votes.keys.first(where: { (votes[$0]?.count ?? 0) * 2 > gaps.count }),
              (2...Self.rotatingSignals.count).contains(step) else { return nil }
        return step
    }

    private func sensorCoverage(_ key: String) -> (fraction: Double?, estimated: Bool) {
        guard duration > 0, let stat = stats[key] else { return (nil, false) }
        let stride = historicalStride(for: key, stat: stat)
        if let seconds = stat.covered, stride == nil {
            return (min(1, max(0, seconds / duration)), false)
        }
        let end = endTime
        var previous: (index: Int, time: Date)?
        var latest: Date?
        var samples = 0
        var seconds = 0.0
        for (index, frame) in frames.enumerated() {
            guard frame.time >= start, frame.time <= end,
                  frame.time > (latest ?? .distantPast) else { return (nil, false) }
            if let latest, frame.time.timeIntervalSince(latest) > Trip.sampleWindow { previous = nil }
            latest = frame.time
            guard frame.values[key]?.isFinite == true else { continue }
            if let previous {
                let width = frame.scheduledExtra == key ? frame.rotationWidth ?? 1 : stride ?? 1
                let delta = frame.time.timeIntervalSince(previous.time)
                if index - previous.index == width && delta <= Trip.rotationWindow(width) {
                    seconds += delta
                }
            }
            previous = (index, frame.time)
            samples += 1
        }
        return samples >= 2 ? (min(1, seconds / duration), true) : (nil, false)
    }

    func coverageFraction(for key: String) -> Double? { sensorCoverage(key).fraction }

    func assessment(_ region: NX300VehicleRegion) -> TripAssessment {
        let event = events.first { $0.region == region }
        let warning = event != nil
        let key: String? = switch region {
        case .engine: "coolantTemperature"
        case .electrical: "controlModuleVoltage"
        default: nil
        }
        let stat = key.flatMap { stats[$0] }
        let measurement = key.map { sensorCoverage($0) }
        let fraction = measurement?.fraction
        let estimated = measurement?.estimated == true
        let thinned = estimated && (strideSize > 1 || frames.count < self.count)
        let count = stat?.count ?? 0
        let coverage: String
        if let fraction, fraction > 0 {
            let percent = fraction < 0.01 ? "<1" : String(Int(fraction * 100))
            coverage = (estimated ? "≈ " : "") + percent + "% sampled"
        } else {
            coverage = count > 0 ? "\(count) readings" : "No samples"
        }
        func result(_ title: String, _ message: String, _ confidence: TripAssessment.Confidence,
                    _ basis: String, evidence: String? = nil) -> TripAssessment {
            TripAssessment(region: region, warning: warning, title: warning ? "Warning" : title,
                message: message, coverage: evidence ?? coverage, confidence: confidence,
                basis: basis, fraction: fraction)
        }
        if let event {
            let heat = region == .engine && event.duration >= 10
            let lamp = region == .emissions && event.evidence.contains("check engine light")
            let detail = heat ? "The engine stayed unusually hot in several readings. Check the temperature gauge and discuss it with a technician." :
                lamp ? "The car reported a check engine light. Have the fault codes reviewed." :
                "The car reported a problem code. It may predate this drive. Review it in Advanced Tools."
            return result("Warning", detail, .moderate,
                          heat ? "Repeated readings support this observation. The limit is not specific to this vehicle." :
                          "The car reported this event. Its cause is unconfirmed.",
                          evidence: heat ? coverage : "\(events.filter { $0.region == region }.count) events")
        }
        if region == .emissions {
            if let r = readiness {
                let pending = r.total - r.completed
                let title = r.confirmed > 0 ? "Codes reported" : r.total == 0 ? "Light checked" : pending > 0 ? "Checks pending" : "Checks complete"
                let detail = r.confirmed > 0 ? "The car reported stored codes. Open Advanced Tools to review them." :
                    r.total == 0 ? "The check engine light was off at the last check. No self-test results were available." :
                    pending > 0 ? "The car hasn’t finished all its self-checks. This alone doesn’t mean something is wrong." :
                    "The car completed its reported self-checks. This does not measure tailpipe pollution."
                return result(title, detail, .moderate, "Latest vehicle snapshot at \(r.time.formatted(date: .omitted, time: .standard)).",
                              evidence: r.total > 0 ? "\(r.completed)/\(r.total) self-checks" : "\(r.checks) snapshots")
            }
            if codeChecks > 0 {
                return result("Codes checked", "CarPal checked for fault codes. The car’s emissions self-check results weren’t recorded.",
                              .low, "Code checks alone cannot assess emissions.", evidence: "\(codeChecks) code checks")
            }
        }
        guard let stat else {
            return result("Not measured", region == .tires ? "CarPal didn’t read tire pressure. Use a tire gauge to check it." :
                "No direct readings were saved for this system.", .unknown, "No assessment available.")
        }
        // Confidence applies to the narrow observation, never to component health.
        let valid = region == .engine ? stat.minimum > -40 && stat.peak < 215 : stat.minimum > 0
        let confidence: TripAssessment.Confidence
        let reason: String
        if !valid {
            confidence = .low
            reason = "Some values are outside the usable range."
        } else if region == .engine && stat.peak >= 110 {
            confidence = .low
            reason = "A peak alone cannot establish sustained heat."
        } else if duration < 15 || count < 4 {
            confidence = .low
            reason = "At least four readings and 15 seconds are needed."
        } else if let fraction {
            if fraction < 0.5 {
                confidence = .low
                reason = "Connected readings cover less than half the trip."
            } else if thinned {
                confidence = .moderate
                reason = "Only a subset of timestamps was saved. Confidence is capped at moderate."
            } else if count >= 10 && fraction >= 0.8 && duration >= 60 {
                confidence = .high
                reason = "At least 10 readings covered 80% or more of a drive lasting at least one minute."
            } else {
                confidence = .moderate
                reason = "High confidence needs 10 readings, a minute of travel and 80% coverage."
            }
        } else {
            confidence = .low
            reason = "The saved timestamps cannot establish how much of this trip was sampled."
        }
        let source = estimated ? "Coverage estimated from saved timestamps. " : ""
        let cadence = region == .electrical && (stat.scheduledReads != nil || estimated)
            ? "Coverage follows the voltage sampling schedule. " : ""
        let basis = "\(count) readings. " + source + cadence + reason
        if !valid { return result("Check readings", "Some values may be invalid. Compare with another drive.", .low, basis) }
        if region == .engine {
            if stat.peak >= 110 {
                return result("Review peak", "A high reading appeared. There wasn’t enough evidence to confirm lasting heat. Check the temperature gauge.", .low, basis)
            }
            return result(confidence == .low ? "Brief sample" : "No heat alert",
                          "No high engine temperature showed up in the readings we have.", confidence, basis)
        }
        let steady = count >= 4 && stat.peak - stat.minimum <= 0.2
        return result(steady ? "Steady readings" : "Power sampled",
                      (steady ? "The car’s power supply varied little in the samples." : "CarPal recorded the power supplied to the car’s computer.") +
                      " This cannot tell how well the battery holds a charge.", confidence, basis)
    }

    struct Brief {
        let title: String
        let finding: String
        let next: String
        var attention = false
    }

    var driverTakeaway: String { brief.finding }

    var brief: Brief {
        if let heat = events.first(where: { $0.region == .engine && $0.duration >= 10 }) {
            let elapsed = Duration.seconds(heat.duration).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
            return Brief(title: "Engine ran hot",
                finding: "At \(heat.time.formatted(date: .omitted, time: .shortened)), coolant readings stayed at or above 110°C for \(elapsed.trimmingCharacters(in: CharacterSet(charactersIn: "."))).",
                next: heat.action, attention: true)
        }
        if readiness?.lightOn == true || events.contains(where: { $0.evidence.contains("check engine light") }) {
            return Brief(title: "Engine light reported", finding: "Your car reported the check engine light during this drive.",
                         next: "Have a technician review the fault codes to find out why.", attention: true)
        }
        if let event = events.first {
            return Brief(title: "Fault code reported", finding: event.evidence, next: event.action, attention: true)
        }
        if (readiness?.confirmed ?? 0) > 0 || !codeStates.isEmpty {
            return Brief(title: "Fault codes reported", finding: "Your car has stored codes that may predate this drive.",
                         next: "Review the codes in Advanced Tools.", attention: true)
        }
        let engine = assessment(.engine)
        if let temp = stats["coolantTemperature"], temp.peak >= 110 && temp.peak < 215 && temp.minimum > -40 {
            return Brief(title: "Temperature peaked at \(temp.peak.formatted())°C",
                         finding: "There weren’t enough consecutive readings to tell how long it lasted.",
                         next: "Check the temperature gauge and review the engine readings below.", attention: true)
        }
        if let r = readiness, r.total > r.completed {
            return Brief(title: "Self-checks in progress",
                         finding: "Your car finished \(r.completed) of \(r.total) emissions checks. An unfinished check alone doesn’t indicate a fault.",
                         next: "Look for progress in the next trip report.")
        }
        if codeChecks > 0 || readiness != nil {
            let codes = codeChecks == 1 ? "CarPal checked once during this drive." : "CarPal checked \(codeChecks) times during this drive."
            let light = "The check engine light was off at the last check."
            let finding = codeChecks == 0
                ? "CarPal checked the light but didn’t read individual fault codes."
                : codes + (readiness == nil ? "" : " " + light)
            return Brief(title: codeChecks > 0 ? "No fault codes found" : "Engine light was off",
                         finding: finding,
                         next: codeChecks == 0 ? "For a fault code check, open Advanced Tools when parked." : engine.confidence == .low || engine.confidence == .unknown
                            ? "Keep the adapter connected on your next drive for a clearer picture of engine temperature."
                            : "These checks suggest no extra action. Keep your usual service schedule.")
        }
        if engine.confidence == .high || engine.confidence == .moderate {
            return Brief(title: "No high temperature recorded", finding: "CarPal sampled engine temperature but didn’t check for fault codes.",
                         next: "For a fault code check, open Advanced Tools when parked.")
        }
        return Brief(title: "Limited vehicle data",
                     finding: hasOBD ? "There’s too little information to assess engine temperature or rule out fault codes." : "This trip has no vehicle readings.",
                     next: "Check the adapter connection before your next drive.")
    }
}
