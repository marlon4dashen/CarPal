import Foundation
import Testing
@testable import CarPal

@MainActor
struct TripAssessmentTests {
    let base = Date(timeIntervalSince1970: 2000)
    func drive(samples: Int) -> Trip {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: true,
                        start: base, last: TripFrame(time: base, values: [:]))
        for index in 0...12 {
            var values = ["vehicleSpeed": 25.0]
            if index < samples {
                values["controlModuleVoltage"] = index.isMultiple(of: 2) ? 13.7 : 13.8
                values["coolantTemperature"] = 90
            }
            trip.record(TripFrame(time: base.addingTimeInterval(Double(index * 5)), values: values))
        }
        return trip
    }

    private func rotated(cycles: Int = 225, legacy: Bool = false, missed: Int? = nil,
                         pauseAt: Int? = nil, width: Int = 5) -> Trip {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: true,
                        start: base, last: TripFrame(time: base, values: [:]))
        for i in 0..<cycles {
            if i == pauseAt { trip.interrupt() }
            var values = ["vehicleSpeed": 40.0, "coolantTemperature": 85.0]
            let voltageTurn = i % width == 0
            if voltageTurn && i != missed { values["controlModuleVoltage"] = 13.8 }
            trip.record(TripFrame(time: base.addingTimeInterval(Double(i * 6)), values: values,
                                  scheduledExtra: !legacy && voltageTurn ? "controlModuleVoltage" : nil,
                                  rotationWidth: legacy ? nil : width))
        }
        return trip
    }

    @Test func fortyFiveRegularVoltageReadings() throws {
        for legacy in [true, false] {
            let trip = rotated(legacy: legacy)
            let restored = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
            let item = restored.assessment(.electrical)
            #expect(restored.stats["controlModuleVoltage"]?.count == 45)
            #expect(item.fraction == 220.0 / 224)
            #expect(item.coverage.contains("≈") == legacy)
            #expect(item.confidence == .high)
            #expect(restored.assessment(.engine).fraction == 1)
        }
    }

    @Test func missedTurnsAndDisconnectsBreakCoverage() {
        for legacy in [true, false] {
            let missed = rotated(legacy: legacy, missed: 50)
            #expect(missed.coverageFraction(for: "controlModuleVoltage") == 210.0 / 224)
        }
        let paused = rotated(pauseAt: 52)
        #expect(paused.coverageFraction(for: "controlModuleVoltage") == 215.0 / 224)
        let long = rotated(cycles: 701, width: 3)
        #expect(long.strideSize > 1)
        #expect(long.coverageFraction(for: "controlModuleVoltage") == 699.0 / 700)
    }

    @Test func clusteredVoltageDoesNotRepresentWholeDrive() {
        var trip = rotated()
        for i in 225...900 {
            trip.record(TripFrame(time: base.addingTimeInterval(Double(i * 6)), values: ["vehicleSpeed": 40]))
        }
        #expect(trip.stats["controlModuleVoltage"]?.count == 45)
        #expect(trip.assessment(.electrical).confidence == .low)
    }

    @Test func independentScopeAndConfidence() {
        let sparse = drive(samples: 4)
        #expect(sparse.observedSeconds == 60)
        let item = sparse.assessment(.electrical)
        #expect(item.title == "Steady readings")
        #expect(item.fraction == 0.25 && item.confidence == .low)
        #expect(item.message.contains("cannot tell"))
        #expect(drive(samples: 7).assessment(.engine).confidence == .moderate)
        #expect(drive(samples: 13).assessment(.engine).confidence == .high)
        #expect(sparse.assessment(.tires).confidence == .unknown)
    }

    @Test func readinessSnapshotAndLamp() throws {
        var trip = drive(samples: 0)
        trip.recordCodes(TroubleCodeReport(), at: trip.last.time)
        #expect(trip.assessment(.emissions).title == "Codes checked")
        let monitor = ReadinessMonitor(id: "cat", name: "Catalyst", isComplete: false)
        for second in 1...3 {
            trip.observeReadiness(ReadinessReport(isMILOn: second > 1, confirmedDTCCount: 0,
                ignitionType: .spark, monitors: [monitor]), at: base.addingTimeInterval(Double(second)))
            if second == 1 {
                #expect(trip.events.isEmpty)
                #expect(trip.assessment(.emissions).title == "Checks pending")
            }
        }
        let copy = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        #expect(copy.events.count == 1 && copy.readiness?.checks == 3)
        #expect(copy.assessment(.emissions).warning)
        #expect(copy.driverTakeaway.contains("check engine"))
    }

    @Test func historical226SamplesRecoverWithoutChangingPayload() throws {
        var trip = Trip(id: UUID(), vehicleID: UUID(), name: "Test", simulated: true,
                        start: base, last: TripFrame(time: base, values: [:]))
        for i in 0...225 {
            trip.record(TripFrame(time: base.addingTimeInterval(981 * Double(i) / 225),
                                  values: ["coolantTemperature": 85]))
        }
        trip.stats["coolantTemperature"]?.covered = nil
        let saved = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        let item = saved.assessment(.engine)
        #expect(item.confidence == .high && item.fraction == 1)
        #expect(item.coverage.contains("≈") && item.basis.contains("226"))
        #expect(saved.stats["coolantTemperature"]?.covered == nil)
        #expect(saved.status(.engine) == "No anomaly observed")
    }

    @Test func legacyGapsAndMeasuredZero() {
        var trip = drive(samples: 13)
        trip.stats["controlModuleVoltage"]?.covered = nil
        trip.stats["coolantTemperature"]?.covered = 0
        #expect(trip.assessment(.engine).fraction == 0)
        trip.frames[2] = TripFrame(time: trip.frames[2].time, values: ["vehicleSpeed": 25])
        trip.frames.removeSubrange(4...9)
        #expect(trip.assessment(.electrical).fraction == 0.25)
        #expect(trip.assessment(.electrical).confidence == .low)
        trip.frames.reverse()
        #expect(trip.assessment(.electrical).fraction == nil)
    }

    @Test func legacyDownsamplingCapsConfidence() {
        var trip = drive(samples: 13)
        trip.stats["coolantTemperature"]?.covered = nil
        trip.strideSize = 2
        trip.frames = trip.frames.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
        #expect(trip.assessment(.engine).confidence == .moderate)
    }

    @Test func legacyCoverageAndSummaryGuard() {
        var trip = drive(samples: 13)
        trip.stats["coolantTemperature"]?.covered = nil
        #expect(trip.assessment(.engine).fraction == 1)
        #expect(trip.assessment(.engine).confidence == .high)
        trip.frames = []
        #expect(trip.assessment(.engine).fraction == nil)
        #expect(trip.assessment(.engine).confidence == .low)
        #expect(trip.summaryDetail(index: -1) == nil)
        #expect(trip.summaryDetail(index: 100) == nil)
        #expect(trip.summaryDetail(index: 0) == trip.assessment(.electrical).message)
    }

    @Test func briefUsesActualChecksAndSeparatesMissingData() {
        var trip = drive(samples: 13)
        #expect(trip.brief.finding.contains("weren’t checked"))
        trip.readiness = TripReadiness(time: base, completed: 5, total: 5, lightOn: false, confirmed: 0, checks: 1)
        #expect(trip.brief.title == "Engine light was off")
        trip.recordCodes(TroubleCodeReport(), at: base)
        trip.recordCodes(TroubleCodeReport(), at: base.addingTimeInterval(50))
        #expect(trip.brief.title == "No fault codes found")
        #expect(trip.brief.finding == "The check engine light was off at the last check.")
        #expect(trip.supportingFacts.first?.contains("all 5") == true)
        trip.readiness?.completed = 3
        #expect(trip.brief.finding.contains("3 of 5"))
        trip.readiness?.confirmed = 1
        #expect(trip.brief.attention)
        trip.events.append(TripEvent(time: base, region: .engine, evidence: "Heat", action: "Review readings", duration: 15))
        #expect(trip.brief.title == "Engine ran hot")
        #expect(trip.brief.next == "Review readings")
    }

    @Test func briefDoesNotReassureFromMissingOrIsolatedReadings() {
        var trip = drive(samples: 1)
        trip.stats = [:]
        #expect(trip.brief.title == "Limited vehicle data")
        #expect(trip.supportingFacts.isEmpty)
        trip = drive(samples: 1)
        trip.stats["coolantTemperature"]?.peak = 112
        trip.recordCodes(TroubleCodeReport(), at: base)
        #expect(trip.brief.attention)
        #expect(trip.brief.title.contains("112"))
        #expect(trip.brief.title != "Engine ran hot")
    }
}
