import Foundation

struct CoolantEvidencePoint: Codable {
    let time: Double
    let celsius: Double
    let segment: Int
}

/// Full resolution observations retained when chart frames are thinned.
struct TripEvidenceSummary: Codable {
    var version = 1
    var waitingSeconds = 0.0
    var runningWaitSeconds = 0.0
    var offWaitSeconds = 0.0
    var unknownRPMWaitSeconds = 0.0
    var movingSeconds = 0.0
    var unknownSeconds = 0.0
    var idleFuelLitres = 0.0
    var idleFuelSeconds = 0.0
    var idleFuelProvisional = false
    var departureCoolantCelsius: Double?
    var departureCoolantDelay: TimeInterval?
    var referenceCrossingSeconds: TimeInterval?
    var coolantAlreadyAboveReference = false
    var coolantCoverageBroken = false
    var coolantPoints = [CoolantEvidencePoint]()
    private var coolantSegment = 0
    private var coolantStride = 1
    private var coolantCount = 0
    private var pendingWaitSeconds = 0.0
    private var pendingRunningSeconds = 0.0
    private var pendingOffSeconds = 0.0
    private var pendingUnknownRPMSeconds = 0.0
    private var pendingFuelLitres = 0.0
    private var pendingFuelSeconds = 0.0
    private var pendingFuelProvisional = false
    private var lastValidCoolantTime: Date?
    private var coolantGap = false

    var coolDepartureObserved: Bool {
        guard let temperature = departureCoolantCelsius else { return false }
        return temperature < 30 && (departureCoolantDelay ?? .infinity) <= 10
    }

    mutating func interrupt() {
        discardPendingWait()
        coolantGap = true
        if referenceCrossingSeconds == nil { coolantCoverageBroken = true }
        coolantSegment += 1
    }

    mutating func finish() { discardPendingWait() }

    mutating func observe(previous: TripFrame, current: TripFrame, start: Date, interrupted: Bool,
                          acceptedFuelLitres: Double, acceptedFuelSeconds: Double, provisionalFuel: Bool) {
        let dt = current.time.timeIntervalSince(previous.time)
        let continuous = !interrupted && dt <= 10
        if dt > 0 && !continuous {
            discardPendingWait()
            if !coolantGap { coolantSegment += 1 }
            coolantGap = true
        }

        if coolantGap, lastValidCoolantTime != nil, referenceCrossingSeconds == nil { coolantCoverageBroken = true }
        if let rpm = current.rpm, rpm > 0,
           let coolant = current.values["coolantTemperature"], coolant.isFinite,
           (-40...215).contains(coolant) {
            if departureCoolantCelsius == nil, let speed = current.speed, speed > 0 {
                departureCoolantCelsius = coolant
                departureCoolantDelay = current.time.timeIntervalSince(start)
                coolantAlreadyAboveReference = coolant >= 80
            } else if departureCoolantCelsius != nil && !coolantAlreadyAboveReference &&
                        referenceCrossingSeconds == nil && coolant >= 80 {
                if continuous && !coolantGap && !coolantCoverageBroken && lastValidCoolantTime == previous.time,
                   let prior = previous.values["coolantTemperature"], prior < 80 {
                    referenceCrossingSeconds = current.time.timeIntervalSince(start)
                } else { coolantCoverageBroken = true }
            }
            if coolantCount.isMultiple(of: coolantStride) {
                coolantPoints.append(.init(time: current.time.timeIntervalSince(start), celsius: coolant, segment: coolantSegment))
                if coolantPoints.count >= 600 {
                    coolantPoints = coolantPoints.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
                    coolantStride *= 2
                }
            }
            coolantCount += 1
            lastValidCoolantTime = current.time
            coolantGap = false
        } else {
            if lastValidCoolantTime != nil && !coolantGap { coolantSegment += 1 }
            coolantGap = true
        }

        guard dt > 0 else { return }

        guard continuous, let u = previous.speed, let v = current.speed,
              u.isFinite, v.isFinite, (0...255).contains(u), (0...255).contains(v) else {
            unknownSeconds += dt
            discardPendingWait()
            return
        }
        if u > 0 && v > 0 {
            movingSeconds += dt
            commitPendingWait()
        } else if u == 0 && v == 0 {
            pendingWaitSeconds += dt
            let a = previous.rpm, b = current.rpm
            if let a, let b, a.isFinite, b.isFinite, a > 0, b > 0 {
                pendingRunningSeconds += dt
                if acceptedFuelSeconds > 0 {
                    pendingFuelSeconds += acceptedFuelSeconds
                    pendingFuelLitres += acceptedFuelLitres
                    pendingFuelProvisional = pendingFuelProvisional || provisionalFuel
                }
            } else if a == 0 && b == 0 {
                pendingOffSeconds += dt
            } else {
                pendingUnknownRPMSeconds += dt
            }
        } else {
            unknownSeconds += dt
            if v > 0 { commitPendingWait() }
        }
    }

    private mutating func commitPendingWait() {
        waitingSeconds += pendingWaitSeconds
        runningWaitSeconds += pendingRunningSeconds
        offWaitSeconds += pendingOffSeconds
        unknownRPMWaitSeconds += pendingUnknownRPMSeconds
        idleFuelSeconds += pendingFuelSeconds
        idleFuelLitres += pendingFuelLitres
        idleFuelProvisional = idleFuelProvisional || pendingFuelProvisional
        clearPendingWait()
    }

    private mutating func discardPendingWait() {
        unknownSeconds += pendingWaitSeconds
        clearPendingWait()
    }

    private mutating func clearPendingWait() {
        pendingWaitSeconds = 0
        pendingRunningSeconds = 0
        pendingOffSeconds = 0
        pendingUnknownRPMSeconds = 0
        pendingFuelSeconds = 0
        pendingFuelLitres = 0
        pendingFuelProvisional = false
    }
}
