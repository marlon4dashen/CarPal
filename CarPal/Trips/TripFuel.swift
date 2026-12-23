import Foundation

// Kept separate from general-purpose live signals. 019D has two words and different units.
nonisolated struct TripFuelPlan: Sendable {
    var flow = false
    var tank = false
    var type: UInt8?
    var profileGasoline = false

    var gasoline: Bool { type.map { $0 == 1 } ?? profileGasoline }
}

protocol TripFuelReading: Sendable {
    func fuelPlan(profileGasoline: Bool, direct: Bool) async throws -> TripFuelPlan
    func readFuelPID(_ pid: UInt8) async throws -> CapabilityScan.Reply
}

nonisolated struct FuelObservation: Codable {
    var type: UInt8?
    var tank: UInt8?
    var tankDelay: Double?
    var engineWord: UInt16?
    var vehicleWord: UInt16?
    var flowDelay: Double?
    var outcome: String?
    var profileGasoline: Bool?

    static let gramsPerLitre = 730.0
    static let gramsPerCount = 0.02

    mutating func capture(_ reply: CapabilityScan.Reply, delay: Double) {
        flowDelay = delay
        outcome = reply.outcome.rawValue
        guard reply.received else { return }
        guard reply.pid == 0x9D, reply.payloads.count == 1,
              let hex = reply.payloads.first, hex.count == 8,
              let raw = UInt32(hex, radix: 16) else { outcome = "ambiguousOrInvalid"; return }
        engineWord = UInt16(raw >> 16)
        vehicleWord = UInt16(truncatingIfNeeded: raw)
        if vehicleWord == .max { outcome = "unavailable" }
        else if !(0...1).contains(delay) { outcome = "late" }
    }

    var provisionalRate: Double? {
        guard outcome == "received", let delay = flowDelay, (0...1).contains(delay),
              let word = vehicleWord, word != .max,
              type.map({ $0 == 1 }) ?? (profileGasoline == true) else { return nil }
        return Double(word) * Self.gramsPerCount * 3600 / Self.gramsPerLitre
    }
}

struct TankReading: Codable {
    let raw: UInt8
    let time: Date
    var percent: Double { Double(raw) * 100 / 255 }
}

// An allowlist keeps identifiers, wall-clock times, coordinates and adapter text out of Files.
struct TripFuelExport: Encodable {
    struct Sample: Encodable {
        let elapsedSeconds: Double
        let segment: Int
        let speedKmh, rpm, airflowGramsPerSecond, directLitresPerHour: Double?
        let raw019D, engineWord019D: UInt16?
        let flowDelaySeconds: Double?
        let outcome: String?
        let gramsPerSecond: Double?
        let raw012F, raw0151: UInt8?
        let tankDelaySeconds: Double?
        let profileGasoline: Bool?

        init(_ frame: TripFrame, start: Date) {
            let obs = frame.fuelObservation
            elapsedSeconds = frame.time.timeIntervalSince(start)
            segment = frame.recordingSegment ?? 0
            speedKmh = frame.speed
            rpm = frame.rpm
            airflowGramsPerSecond = frame.values["massAirFlow"]
            directLitresPerHour = frame.values["engineFuelRate"]
            raw019D = obs?.vehicleWord
            engineWord019D = obs?.engineWord
            flowDelaySeconds = obs?.flowDelay
            outcome = obs?.outcome
            gramsPerSecond = obs?.vehicleWord.flatMap { $0 == .max ? nil : Double($0) * FuelObservation.gramsPerCount }
            raw012F = obs?.tank
            raw0151 = obs?.type
            tankDelaySeconds = obs?.tankDelay
            profileGasoline = obs?.profileGasoline
        }
    }

    let schemaVersion: Int
    let simulated, provisional, partial: Bool
    let source: String?
    let durationSeconds, coveredSeconds, coveredKm, litres, distanceKm: Double?
    let assumedGramsPerLitre, gramsPerSecondPerCount: Double?
    let raw0151: UInt8?
    let lastTankPercent, lastTankElapsedSeconds: Double?
    let recordedFrames, retentionStride: Int
    let samples: [Sample]

    init(_ trip: Trip) {
        let summary = FuelSummary(trip: trip)
        schemaVersion = 1
        simulated = trip.simulated
        provisional = summary.provisional
        source = summary.litres == nil ? nil : provisional ? "019D" : "015E"
        partial = summary.partial
        durationSeconds = trip.duration
        distanceKm = summary.km
        coveredSeconds = summary.litres == nil ? nil : trip.fuel?.seconds
        coveredKm = summary.litres == nil ? nil : summary.fuelKM
        litres = summary.litres
        assumedGramsPerLitre = provisional ? FuelObservation.gramsPerLitre : nil
        gramsPerSecondPerCount = provisional ? FuelObservation.gramsPerCount : nil
        raw0151 = trip.reportedFuelType
        lastTankPercent = trip.lastTank?.percent
        lastTankElapsedSeconds = trip.lastTank?.time.timeIntervalSince(trip.start)
        recordedFrames = trip.count
        retentionStride = trip.strideSize
        samples = trip.frames.map { Sample($0, start: trip.start) }
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
