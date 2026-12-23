import SwiftUI
import CoreLocation
import Foundation
import Testing
import SwiftData
@testable import CarPal

@MainActor
struct TripTests {
    let car = UUID()
    let base = Date(timeIntervalSince1970: 1000)

    @Test(arguments: ["America/Chicago", "America/Toronto"])
    func savedClock(destination: String) throws {
        let start = try #require(ISO8601DateFormatter().date(from: "2025-11-02T05:30:00Z"))
        var session = TripSession()
        for second in stride(from: 0, through: 3600, by: 20) {
            let zone = try #require(TimeZone(identifier: second == 0 ? "America/Toronto" : destination))
            let frame = TripFrame(time: start.addingTimeInterval(Double(second)), values: ["vehicleSpeed": 40])
            _ = session.receive(frame, vehicle: car, name: "Test", simulated: false, combustion: true, zone: zone)
        }
        let result = session.close(reason: .readingsLost)
        let trip = try #require(result)
        let row = TripRecord(trip, data: try JSONEncoder().encode(trip))
        let saved = try #require(row.trip)
        #expect(saved.start == start)
        #expect(saved.endTime == start.addingTimeInterval(3600))
        #expect(saved.duration == 3600)
        #expect(saved.clock?.departure?.zone == "America/Toronto")
        #expect(saved.clock?.departure?.offsetSeconds == -14400)
        #expect(saved.arrivalClock?.zone == destination)
        #expect(saved.arrivalClock?.offsetSeconds == -18000)
    }

    @Test func legacyClockRemainsUnknown() throws {
        var session = TripSession()
        push(&session, 0)
        push(&session, 5)
        let result = session.close(reason: .readingsLost)
        var trip = try #require(result)
        trip.clock = nil
        let original = try JSONEncoder().encode(trip)
        let row = TripRecord(trip, data: original)
        for _ in 0..<2 {
            let decoded = try #require(row.trip)
            #expect(decoded.clock == nil)
            #expect(decoded.arrivalClock == nil)
            #expect(row.payload == original)
        }
    }

    @discardableResult
    func push(_ session: inout TripSession, _ second: Double, speed: Double? = 36,
              rpm: Double? = 1200, temp: Double? = 90, combustion: Bool = true) -> Trip? {
        var values = [String: Double]()
        values["vehicleSpeed"] = speed
        values["engineRPM"] = rpm
        values["coolantTemperature"] = temp
        let frame = TripFrame(time: base.addingTimeInterval(second), values: values)
        return session.receive(frame, vehicle: car, name: "Test", simulated: true, combustion: combustion)
    }

    @Test func shutdownSurvivesCheckpointWithoutVIN() throws {
        var s = TripSession()
        push(&s, 0)
        push(&s, 5)
        push(&s, 10, speed: 0, rpm: 0)
        #expect(s.gap(at: base.addingTimeInterval(11)) == nil)
        let data = try JSONEncoder().encode(s.active)
        var restored = TripSession(active: try JSONDecoder().decode(Trip.self, from: data))
        let result = restored.gap(at: base.addingTimeInterval(40))
        let report = try #require(result)
        #expect(report.endReason == .estimatedStop && !report.partial && report.duration == 10)
        #expect(restored.gap(at: base.addingTimeInterval(500)) == nil)
    }

    @Test func parkedLossAndShortTrafficStop() throws {
        var s = TripSession()
        push(&s, 0)
        push(&s, 5)
        push(&s, 10, speed: 0)
        #expect(s.lossDelay == s.interruptionLimit)
        push(&s, 15, speed: 0)
        #expect(s.lossDelay == 75)
        push(&s, 20)
        #expect(s.lossDelay == s.interruptionLimit)
        push(&s, 25, speed: 0)
        push(&s, 30, speed: 0)
        #expect(s.gap(at: base.addingTimeInterval(105))?.endReason == .estimatedStop)
    }

    @Test func movementAndStartStop() throws {
        var s = TripSession(stopDelay: 15)
        push(&s, 0, speed: 0)
        push(&s, 5, speed: nil)
        push(&s, 10)
        #expect(s.active == nil)
        push(&s, 15)
        push(&s, 20, speed: 0, rpm: 0)
        push(&s, 30, speed: 0, rpm: 0)
        push(&s, 35)
        push(&s, 40, speed: 0, rpm: 0)
        let report = try #require(push(&s, 55, speed: 0, rpm: 0))
        #expect(report.finished && !report.partial)
        #expect(report.status(.engine) == "No anomaly observed")
        #expect(report.status(.tires) == "Not monitored")
        #expect(report.duration == 30)
        #expect(report.endReason == .confirmedStop && report.coverageNote == nil)
        #expect(push(&s, 60, speed: 0, rpm: 0) == nil)
    }

    @Test func missingSensorsAndHybridStops() throws {
        var s = TripSession(stopDelay: 10)
        for i in 0...5 {
            push(&s, Double(i * 5), speed: i < 2 ? 30 : 0, rpm: 0, temp: nil, combustion: false)
        }
        let trip = try #require(s.active)
        #expect(trip.status(.engine) == "Insufficient data")
        #expect(trip.status(.electrical) == "Not monitored")
        #expect(s.gap(at: base.addingTimeInterval(26)) == nil)
        #expect(s.gap(at: base.addingTimeInterval(326))?.partial == true)
    }

    @Test func noiseAndRepeatedEvents() throws {
        var s = TripSession()
        for i in 0...7 { push(&s, Double(i * 5), temp: i == 1 || i >= 4 ? 111 : 90) }
        let codes = TroubleCodeReport(confirmed: [.init(code: "P0420", summary: "Observed")])
        s.active?.recordCodes(codes, at: base.addingTimeInterval(36))
        s.active?.recordCodes(codes, at: base.addingTimeInterval(37))
        let completed = s.close(reason: .monitoringDisabled)
        let report = try #require(completed)
        #expect(report.events.count == 2)
        #expect(report.events.first?.duration == 15)
        #expect(report.status(.emissions) == "Warning")
        #expect(report.status(.engine) == "Warning")
    }

    @Test func durableRecoveryAndScope() throws {
        let container = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let db = ModelContext(container)
        var s = TripSession()
        push(&s, 0)
        push(&s, 5)
        let initial = try #require(s.active)
        try TripRecord.save(initial, in: db)
        #expect(try TripRecord.restore(car, simulated: false, in: db) == nil)
        #expect(try TripRecord.restore(UUID(), simulated: true, in: db) == nil)
        let fresh = ModelContext(container)
        var resumed = TripSession(active: try TripRecord.restore(car, simulated: true, in: fresh))
        _ = resumed.gap(at: base.addingTimeInterval(8))
        push(&resumed, 17)
        push(&resumed, 22)
        let done = try #require(push(&resumed, 400))
        #expect(done.partial && done.id == initial.id)
        #expect(done.observedSeconds == 10)
        #expect(abs(done.distance - 0.1) < 0.0001)
        #expect(try TripRecord.save(done, in: fresh))
        #expect(try !TripRecord.save(done, in: fresh))
        #expect(try !TripRecord.save(initial, in: fresh))
        let rows = try ModelContext(container).fetch(FetchDescriptor<TripRecord>())
        #expect(rows.count == 1)
        #expect(rows.first?.trip?.insight == done.insight)
    }

    @Test func shortTripAndBoundedHistory() {
        var s = TripSession()
        push(&s, 0)
        push(&s, 2)
        #expect(s.active?.status(.engine) == "Insufficient data")
        for i in 3...10000 { push(&s, Double(i)) }
        #expect((s.active?.frames.count ?? 999) <= 600)
        #expect(s.active?.stats["vehicleSpeed"]?.count == 10000)
    }

    @Test func scriptedAdapterCheckpoint() async throws {
        let db = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let vehicle = VehicleProfileEntity(draft: .lexusNXPreview)
        vehicle.vin = "JTJYARBZ0L2000001"
        let adapter = VehicleIntegration.scripted(scenario: .moving, delay: .zero)
        let monitor = TripMonitor()
        monitor.scenePhase = .active // The test has no SwiftUI scene to start foreground discovery.
        let task = Task {
            await monitor.run(vehicle: vehicle, integration: adapter, container: db,
                              enabled: true, blocked: false, simulated: true)
        }
        defer { task.cancel() }
        for _ in 0..<150 {
            if monitor.status == "Recording trip" { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(monitor.status == "Recording trip")
        task.cancel()
        await task.value
        let context = ModelContext(db)
        let saved = try TripRecord.restore(vehicle.id, simulated: true, in: context)
        #expect(saved?.last.speed == 22)
        #expect(saved?.interrupted == true)
        #expect(try TripRecord.restore(vehicle.id, simulated: false, in: context) == nil)
    }

    @Test func vehiclesCannotShareStartEvidenceOrActiveSamples() throws {
        var s = TripSession()
        push(&s, 0)
        let other = UUID()
        let frame = TripFrame(time: base.addingTimeInterval(5), values: ["vehicleSpeed": 100])
        _ = s.receive(frame, vehicle: other, name: "Other", simulated: true, combustion: true)
        #expect(s.active == nil)
        push(&s, 10)
        #expect(s.active == nil)
        push(&s, 15)
        let foreign = TripFrame(time: base.addingTimeInterval(20), values: ["vehicleSpeed": 120])
        _ = s.receive(foreign, vehicle: other, name: "Other", simulated: true, combustion: true)
        let current = try #require(s.active)
        #expect(current.vehicleID == car)
        #expect(current.stats["vehicleSpeed"]?.peak == 36)
        #expect(current.count == 2)
    }

    @Test func interruptionResetsStopAndTemperatureDebounce() throws {
        var s = TripSession(stopDelay: 15)
        push(&s, 0, temp: 111)
        push(&s, 5, temp: 111)
        _ = s.gap(at: base.addingTimeInterval(6))
        push(&s, 12, temp: 111)
        push(&s, 17, speed: 0, rpm: 0)
        _ = s.gap(at: base.addingTimeInterval(19))
        push(&s, 35, speed: 0, rpm: 0)
        #expect(s.active != nil)
        let report = try #require(push(&s, 50, speed: 0, rpm: 0))
        #expect(report.events.isEmpty)
        #expect(report.partial)
        #expect(report.duration == 35)
    }

    @Test func codeChangeAndRecurrence() throws {
        var s = TripSession()
        push(&s, 0)
        push(&s, 5)
        let code = DiagnosticTroubleCode(code: "P0171", summary: "Stored code")
        let confirmed = TroubleCodeReport(confirmed: [code])
        for (index, codes) in [TroubleCodeReport(pending: [code]), confirmed, confirmed,
                               TroubleCodeReport(), confirmed].enumerated() {
            s.active?.recordCodes(codes, at: base.addingTimeInterval(Double(6 + index)))
        }
        let trip = try #require(s.active)
        #expect(trip.events.count == 3)
        #expect(trip.events.allSatisfy { $0.region == .engine })
        #expect(trip.status(.emissions) == "Insufficient data")
    }

    @Test func expiredCheckpointFinalizesBeforeReconnection() async throws {
        let db = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let vehicle = VehicleProfileEntity(id: car, draft: .lexusNXPreview)
        var session = TripSession()
        push(&session, 0)
        push(&session, 5)
        let checkpoint = try #require(session.active)
        try TripRecord.save(checkpoint, in: ModelContext(db))
        for _ in 0..<2 {
            await TripMonitor().run(vehicle: vehicle, integration: .scripted(), container: db,
                                    enabled: false, blocked: false, simulated: true)
        }
        let rows = try ModelContext(db).fetch(FetchDescriptor<TripRecord>())
        #expect(rows.count == 1)
        let report = try #require(rows.first?.trip)
        #expect(report.finished && report.partial && report.endReason == .readingsLost)
        #expect(report.id == checkpoint.id && report.duration == 5)
        #expect(report.coverageNote != nil)
    }

    @Test func delayedRouteWithoutSpeedSurvivesAdapterPause() throws {
        let first = TripFrame(time: base, values: ["vehicleSpeed": 20])
        var trip = Trip(id: UUID(), vehicleID: car, name: "PrivateName", simulated: false,
                        start: base, last: first)
        trip.diagnostics = TripDiagnostics()
        trip.interrupt()
        var session = TripSession(active: trip)
        for second in [5.0, 20.0] {
            let fix = CLLocation(coordinate: .init(latitude: 43.12345 + second / 10000, longitude: -79.12345),
                                 altitude: 0, horizontalAccuracy: 9, verticalAccuracy: 5,
                                 timestamp: base.addingTimeInterval(second))
            session.locate(fix, now: base.addingTimeInterval(90), activity: .automotive,
                           vehicle: car, name: trip.name, storeRoute: true)
        }
        let saved = try #require(session.active)
        #expect(saved.route?.count == 2 && saved.phone == nil)
        #expect(saved.diagnostics?.longestGapSeconds == 15)
        let json = String(decoding: try TripDebugReport(saved).data(), as: UTF8.self)
        #expect(json.contains("route-2") && !json.contains(car.uuidString))
        #expect(!json.contains("PrivateName") && !json.contains("-79.12345") && !json.contains("latitude"))
    }

    @Test func fullCoverageDoesNotClaimConfirmedShutdown() throws {
        var s = TripSession()
        push(&s, 0)
        push(&s, 5)
        let ended = s.gap(at: base.addingTimeInterval(305))
        let trip = try #require(ended)
        #expect(trip.endReason == .readingsLost && trip.partial)
        #expect(trip.detail.contains("Estimated end") && !trip.detail.contains("Incomplete"))
        #expect(trip.coverageNote?.contains("continuous") == true)
    }

    @Test func stationaryFixSurvivesDistanceFilteringWithoutSavingEveryUpdate() {
        var trip = Trip(id: UUID(), vehicleID: car, name: "Test", simulated: false,
                        start: base, last: TripFrame(time: base, values: ["vehicleSpeed": 20]))
        for second in [0, 10, 11, 21] {
            let time = base.addingTimeInterval(Double(second))
            if second == 10 { trip.record(TripFrame(time: time, values: ["vehicleSpeed": 0, "engineRPM": 800])) }
            let point = CLLocation(coordinate: .init(latitude: 43, longitude: -79),
                                   altitude: 0, horizontalAccuracy: 10, verticalAccuracy: 10, timestamp: time)
            trip.appendLocation(point, now: time)
        }
        #expect(trip.route?.map(\.time) == [base, base.addingTimeInterval(10)])
    }

    @Test func routeUsesOnlyAccurateOrderedTripFixes() throws {
        let first = TripFrame(time: base, values: ["vehicleSpeed": 20])
        var trip = Trip(id: UUID(), vehicleID: car, name: "Test", simulated: false,
                        start: base, last: first)
        func add(_ offset: Double, _ lat: Double, accuracy: Double = 10) {
            let point = CLLocation(coordinate: .init(latitude: lat, longitude: -79),
                altitude: 0, horizontalAccuracy: accuracy, verticalAccuracy: 10,
                timestamp: base.addingTimeInterval(offset))
            trip.appendLocation(point, now: base.addingTimeInterval(15))
        }
        add(-1, 43)
        add(1, 43)
        add(2, 43.00001)
        add(3, 43.001, accuracy: 120)
        add(8, 43.002)
        add(6, 43.003)
        trip.interrupt()
        add(10, 43.004)
        let restored = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        #expect(restored.route?.map(\.latitude) == [43, 43.002])
    }

    @Test func vinLossAndTimeoutDuringAdapterWait() async throws {
        let vin = "JTJYARBZ0L2000001"
        #expect(TripMonitor.identityProblem(nil, expected: vin) != TripMonitor.identityProblem("JTJYARBZ0L2000002", expected: vin))
        #expect(TripMonitor.identityProblem(vin.lowercased(), expected: vin) == nil)
        let db = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let vehicle = VehicleProfileEntity(id: car, draft: .lexusNXPreview)
        let now = Date.now
        let frame = TripFrame(time: now, values: ["vehicleSpeed": 0])
        let trip = Trip(id: UUID(), vehicleID: car, name: "Test", simulated: true, start: now.addingTimeInterval(-60), last: frame)
        try TripRecord.save(trip, in: ModelContext(db))
        let monitor = TripMonitor()
        await monitor.run(vehicle: vehicle, integration: .scripted(), container: db, enabled: false, blocked: false, simulated: true)
        monitor.checkDeadline(at: now.addingTimeInterval(299))
        #expect(monitor.interruptedID == trip.id)
        monitor.checkDeadline(at: now.addingTimeInterval(300))
        monitor.finishInterrupted(trip.id)
        let rows = try ModelContext(db).fetch(FetchDescriptor<TripRecord>())
        #expect(rows.count == 1)
        #expect(rows.first?.trip?.endReason == .readingsLost)
    }
}
