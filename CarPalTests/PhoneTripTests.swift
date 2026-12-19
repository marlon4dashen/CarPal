import CoreLocation
import Foundation
import SwiftData
import Testing
@testable import CarPal

@MainActor
struct PhoneTripTests {
    let id = UUID()
    let base = Date(timeIntervalSince1970: 1000)

    func gps(_ session: inout TripSession, _ t: Double, speed: Double = 12,
             activity: TravelActivity = .automotive, route: Bool = false) {
        let time = base.addingTimeInterval(t)
        let fix = CLLocation(coordinate: .init(latitude: 43 + min(t, 10) * 0.0001, longitude: -79),
                             altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5,
                             course: 0, speed: speed, timestamp: time)
        session.locate(fix, now: time, activity: activity, vehicle: id, name: "Lexus", storeRoute: route)
    }

    @Test func phoneOnlyAndTravelLabels() throws {
        var s = TripSession()
        gps(&s, 0, activity: .walking)
        gps(&s, 5)
        #expect(s.active == nil)
        gps(&s, 10)
        let active = try #require(s.active)
        #expect(!active.hasOBD && active.route == nil && active.usesGPS)
        #expect(active.status(.engine) == "Not monitored")
        #expect(abs(active.estimatedDistance - 0.06) < 0.001)
        gps(&s, 15, speed: 0)
        for t in stride(from: 20.0, through: 140, by: 10) {
            gps(&s, t, speed: 0)
            #expect(s.phoneDeadline(at: base.addingTimeInterval(t)) == nil)
        }
        gps(&s, 145)
        gps(&s, 150, speed: 1, activity: .walking)
        gps(&s, 171, speed: 1, activity: .walking)
        let result = s.phoneDeadline(at: base.addingTimeInterval(171))
        let trip = try #require(result)
        #expect(trip.duration == 145 && trip.id == active.id && !trip.partial)
        #expect(trip.overall == "Travel recorded")
        let container = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let db = ModelContext(container)
        try TripRecord.save(trip, in: db)
        try TripRecord.tag(trip, role: .transit, in: db)
        let rows = try ModelContext(container).fetch(FetchDescriptor<TripRecord>())
        #expect(rows.first?.trip?.role == .transit && rows.count == 1)
    }

    @Test func briefCoolantSampleCannotClearEntireDrive() throws {
        var s = TripSession()
        for second in stride(from: 0, through: 120, by: 5) {
            var values = ["vehicleSpeed": 20.0, "engineRPM": 1200.0]
            if second < 20 { values["coolantTemperature"] = 90 }
            let frame = TripFrame(time: base.addingTimeInterval(Double(second)), values: values)
            _ = s.receive(frame, vehicle: id, name: "Test", simulated: true, combustion: true)
        }
        let result = s.close(reason: .readingsLost)
        let trip = try #require(result)
        #expect(trip.observedSeconds == 120)
        #expect(trip.stats["coolantTemperature"]?.covered == 15)
        #expect(trip.status(.engine) == "Insufficient data")
        #expect(trip.insight.contains("90.0"))
    }

    @Test func unregisteredPhoneRecovery() async throws {
        let container = try ModelContainer(for: TripRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let db = ModelContext(container)
        var s = TripSession()
        for t in [0.0, 5.0] {
            let time = base.addingTimeInterval(t)
            let fix = CLLocation(coordinate: .init(latitude: 43 + t * 0.0001, longitude: -79),
                                 altitude: 0, horizontalAccuracy: 8, verticalAccuracy: 5, course: 0, speed: 12, timestamp: time)
            s.locate(fix, now: time, activity: .automotive, vehicle: TripMonitor.personalID, name: "Phone trip", storeRoute: false)
        }
        let trip = try #require(s.active)
        try TripRecord.save(trip, in: db)
        let monitor = TripMonitor()
        await monitor.run(vehicle: nil, integration: .scripted(), container: container, enabled: false, blocked: false, simulated: false)
        let rows = try ModelContext(container).fetch(FetchDescriptor<TripRecord>())
        #expect(rows.count == 1 && rows.first?.finished == true)
        #expect(rows.first?.trip?.id == trip.id && rows.first?.trip?.hasOBD == false)
        #expect(rows.first?.trip?.partial == true)
    }

    @Test func sparseOBDEnrichesSameTrip() throws {
        var s = TripSession()
        gps(&s, 0, route: true)
        gps(&s, 5, route: true)
        let original = try #require(s.active)
        for t in [10.0, 15, 20] {
            let frame = TripFrame(time: base.addingTimeInterval(t), values: ["engineRPM": 1200, "coolantTemperature": 112])
            _ = s.receive(frame, vehicle: id, name: "Lexus", simulated: false, combustion: true)
        }
        _ = s.gap(at: base.addingTimeInterval(21))
        for t in stride(from: 25.0, through: 400, by: 15) {
            gps(&s, t, route: true)
            #expect(s.gap(at: base.addingTimeInterval(t + 1)) == nil)
        }
        let recovered = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(s.active))
        #expect(recovered.id == original.id && recovered.usesGPS && recovered.observedSeconds == 0)
        #expect(recovered.status(.engine) == "Warning" && recovered.events.count == 1)
        #expect(recovered.route?.count == 3)
        #expect(recovered.stats["vehicleSpeed"] == nil)
    }

    @Test func rememberedAdapterIsVehicleScopedAndSurvivesRelaunch() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let adapter = UUID()
        AdapterBinding(defaults: defaults).save(adapter, for: id)
        let restored = AdapterBinding(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(restored.adapter(for: id) == adapter)
        #expect(restored.adapter(for: UUID()) == nil)
        restored.clear()
        #expect(restored.adapter(for: id) == nil)
    }

    @Test func bluetoothUnavailableAtStartAndMidDrive() throws {
        var session = TripSession()
        gps(&session, 0)
        gps(&session, 5)
        let tripID = try #require(session.active?.id)
        #expect(session.active?.hasOBD == false)
        for t in stride(from: 10.0, through: 360, by: 5) {
            gps(&session, t)
            if [30, 35, 355, 360].contains(t) {
                let frame = TripFrame(time: base.addingTimeInterval(t), values: ["vehicleSpeed": 40])
                #expect(session.receive(frame, vehicle: id, name: "Lexus", simulated: false, combustion: true) == nil)
            } else {
                #expect(session.gap(at: base.addingTimeInterval(t)) == nil)
            }
        }
        let trip = try #require(session.active)
        #expect(trip.id == tripID && trip.usesGPS && trip.route == nil)
        #expect(trip.stats["vehicleSpeed"]?.count == 4)
        #expect(trip.observedSeconds == 10)
        #expect(session.close(reason: .phoneStop)?.id == tripID)
        #expect(session.close(reason: .phoneStop) == nil)
    }

    @Test func backgroundCountersAndLegacyDecoding() throws {
        var log = try JSONDecoder().decode(TripDiagnostics.self, from: JSONEncoder().encode(TripDiagnostics()))
        #expect(log.firstOBDSecond == nil && log.backgroundOBDSweeps == nil)
        log.recordSweep(at: 43.7, background: true)
        log.recordSweep(at: 48.2, background: false)
        log.recordSweep(at: 52, background: true)
        #expect(log.firstOBDSecond == 43)
        #expect(log.backgroundOBDSweeps == 2 && log.foregroundOBDSweeps == 1)
    }

    @Test func bluetoothCallbackWakesSingleMonitor() async {
        let manager = VehicleIntegration.scripted().sessionManager
        let start = ContinuousClock.now
        let wake = Task { @MainActor in
            manager.wakeMonitor()
        }
        await manager.waitForAdapter(upTo: .seconds(5))
        await wake.value
        #expect(start.duration(to: .now) < .seconds(4))
    }
}
