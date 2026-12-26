import Foundation
import SwiftData

nonisolated struct GarageSample: Equatable, Sendable {
    let value: Double
    let date: Date

    init?(reply: CapabilityScan.Reply) {
        guard reply.received, Set(reply.payloads).count == 1,
              let payload = reply.payloads.first else { return nil }
        switch reply.pid {
        case 0x2F:
            guard payload.count == 2, let raw = UInt8(payload, radix: 16) else { return nil }
            value = Double(raw) * 100 / 255
        case 0xA6:
            guard payload.count == 8, let raw = UInt32(payload, radix: 16), raw != .max else { return nil }
            value = Double(raw) / 10
        default: return nil
        }
        date = reply.receivedAt
    }

    init(value: Double, date: Date) {
        self.value = value
        self.date = date
    }
}

@Model
final class GarageReadings {
    @Attribute(.unique) var key: String
    var vehicleID: UUID
    var simulated: Bool
    var tankValue: Double?
    var tankDate: Date?
    var odometerValue: Double?
    var odometerDate: Date?
    var odometerRegressed: Bool = false

    init(vehicleID: UUID, simulated: Bool) {
        self.vehicleID = vehicleID
        self.simulated = simulated
        key = Self.key(vehicleID, simulated)
    }

    static func key(_ vehicle: UUID, _ simulated: Bool) -> String {
        vehicle.uuidString + "/" + String(simulated)
    }

    var tank: GarageSample? {
        guard let tankValue, let tankDate, tankDate <= .now,
              tankValue.isFinite, (0...100).contains(tankValue) else { return nil }
        return GarageSample(value: tankValue, date: tankDate)
    }

    var odometer: GarageSample? {
        guard let odometerValue, let odometerDate, odometerDate <= .now,
              odometerValue.isFinite, odometerValue >= 0 else { return nil }
        return GarageSample(value: odometerValue, date: odometerDate)
    }

    func accept(_ reply: CapabilityScan.Reply, now: Date = .now) {
        guard let sample = GarageSample(reply: reply), sample.date <= now else { return }
        switch reply.pid {
        case 0x2F:
            guard tank.map({ $0.date < sample.date }) ?? true else { return }
            tankValue = sample.value
            tankDate = sample.date
        case 0xA6:
            if let previous = odometer {
                guard previous.date < sample.date else { return }
                guard sample.value >= previous.value else {
                    odometerRegressed = true
                    return
                }
            }
            odometerValue = sample.value
            odometerDate = sample.date
            odometerRegressed = false
        default: break
        }
    }

    static func save(_ replies: [CapabilityScan.Reply], vehicle: UUID, simulated: Bool, context: ModelContext) throws {
        let key = key(vehicle, simulated)
        let existing = try context.fetch(FetchDescriptor<GarageReadings>(predicate: #Predicate { $0.key == key })).first
        let readings = existing ?? GarageReadings(vehicleID: vehicle, simulated: simulated)
        for reply in replies { readings.accept(reply) }
        if existing == nil { context.insert(readings) }
        try context.save()
    }
}
