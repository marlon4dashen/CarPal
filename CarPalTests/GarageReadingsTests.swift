import Foundation
import SwiftData
import Testing
@testable import CarPal

@MainActor
struct GarageReadingsTests {
    private func reply(_ pid: UInt8, _ payloads: [String], date: Date = .now) -> CapabilityScan.Reply {
        .init(pid: pid, command: String(format: "01%02X", pid), outcome: .received,
              payloads: payloads, receivedAt: date)
    }

    @Test func decodingPreservesRealEndpointsAndRejectsAmbiguousData() {
        #expect(GarageSample(reply: reply(0x2F, ["00"]))?.value == 0)
        #expect(GarageSample(reply: reply(0x2F, ["FF"]))?.value == 100)
        #expect(GarageSample(reply: reply(0xA6, ["0001E240"]))?.value == 12_345.6)
        #expect(GarageSample(reply: reply(0x2F, ["01", "02"])) == nil)
        #expect(GarageSample(reply: reply(0xA6, ["FFFFFFFF"])) == nil)
        #expect(GarageSample(reply: reply(0xA6, ["0102"])) == nil)
    }

    @Test func independentDatesAndOdometerRegression() {
        let now = Date.now
        let value = GarageReadings(vehicleID: UUID(), simulated: false)
        value.accept(reply(0x2F, ["00"], date: now.addingTimeInterval(-20)))
        value.accept(reply(0xA6, ["0001E240"], date: now.addingTimeInterval(-10)))
        value.accept(reply(0x2F, ["FF"], date: now.addingTimeInterval(-30)))
        value.accept(reply(0x2F, ["FF"], date: now.addingTimeInterval(60)))
        value.accept(reply(0xA6, ["00000010"], date: now.addingTimeInterval(-5)))
        #expect(value.tank?.value == 0)
        #expect(value.tank?.date == now.addingTimeInterval(-20))
        #expect(value.odometer?.value == 12_345.6)
        #expect(value.odometer?.date == now.addingTimeInterval(-10))
        #expect(value.odometerRegressed)
    }

    @Test func savedPartitionsRemainIndependent() throws {
        let container = try ModelContainer(for: GarageReadings.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let first = UUID()
        let second = UUID()
        try GarageReadings.save([reply(0x2F, ["00"])], vehicle: first, simulated: false, context: context)
        try GarageReadings.save([reply(0x2F, ["FF"])], vehicle: first, simulated: true, context: context)
        try GarageReadings.save([reply(0xA6, ["0001E240"])], vehicle: second, simulated: false, context: context)
        let records = try context.fetch(FetchDescriptor<GarageReadings>())
        #expect(records.count == 3)
        #expect(records.first { $0.vehicleID == first && !$0.simulated }?.tank?.value == 0)
        #expect(records.first { $0.vehicleID == first && $0.simulated }?.tank?.value == 100)
        #expect(records.first { $0.vehicleID == second }?.tank == nil)
    }
}
