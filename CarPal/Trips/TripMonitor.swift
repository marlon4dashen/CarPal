import SwiftUI
import Foundation
import CoreLocation
import SwiftData
import UserNotifications

@Model
final class TripRecord {
    @Attribute(.unique) var id: UUID
    var vehicleID: UUID
    var simulated: Bool
    var start: Date
    var finished: Bool
    var payload: Data
    var title: String
    var detail: String
    var eventCount: Int

    @MainActor init(_ trip: Trip, data: Data) {
        id = trip.id
        vehicleID = trip.vehicleID
        simulated = trip.simulated
        start = trip.start
        finished = trip.finished
        payload = data
        title = trip.overall
        detail = trip.detail
        eventCount = trip.events.count
    }

    @MainActor var trip: Trip? { try? JSONDecoder().decode(Trip.self, from: payload) }

    @MainActor static func restore(_ vehicle: UUID, simulated: Bool, in context: ModelContext) throws -> Trip? {
        let query = FetchDescriptor<TripRecord>(predicate: #Predicate {
            $0.vehicleID == vehicle && $0.simulated == simulated && !$0.finished
        })
        guard let row = try context.fetch(query).first else { return nil }
        return try JSONDecoder().decode(Trip.self, from: row.payload)
    }

    // Only the user's travel label is editable after finalization.
    @MainActor static func tag(_ trip: Trip, role: TravelRole, in context: ModelContext) throws {
        let id = trip.id
        guard let row = try context.fetch(FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == id })).first,
              row.finished, row.vehicleID == trip.vehicleID, row.simulated == trip.simulated,
              var stored = row.trip, stored.phone != nil || stored.hasOBD else { throw CocoaError(.fileReadCorruptFile) }
        stored.role = role
        row.payload = try JSONEncoder().encode(stored)
        row.detail = stored.detail
        do { try context.save() } catch { context.rollback(); throw error }
    }

    @discardableResult
    @MainActor static func save(_ trip: Trip, in context: ModelContext) throws -> Bool {
        let key = trip.id
        let query = FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == key })
        let data = try JSONEncoder().encode(trip)
        if let row = try context.fetch(query).first {
            guard !row.finished, row.vehicleID == trip.vehicleID, row.simulated == trip.simulated else { return false }
            row.payload = data
            row.finished = trip.finished
            row.title = trip.overall
            row.detail = trip.detail
            row.eventCount = trip.events.count
        } else {
            context.insert(TripRecord(trip, data: data))
        }
        do { try context.save() } catch { context.rollback(); throw error }
        return true
    }
}

extension Trip {
    var detail: String { tripLine(distance: true) }

    func tripLine(distance: Bool) -> String {
        let elapsed = Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
        let km = average == nil ? "Distance unavailable" : String(format: "≈ %.2f km", estimatedDistance)
        let prefix = phone == nil ? "" : (role ?? .unknown).rawValue + " · "
        let suffix = endReason == .readingsLost && continuousToLastReading ? " · Estimated end" : partial ? " · Incomplete" : ""
        return prefix + elapsed + (distance ? " · " + km : "") + suffix
    }
}

@Observable
final class TripAlerts: NSObject, UNUserNotificationCenterDelegate {
    static let shared = TripAlerts()
    var destination: UUID?

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse) async {
        let key = response.notification.request.identifier
        await MainActor.run { self.destination = UUID(uuidString: key) }
    }

    static func send(_ trip: Trip) async {
        guard !trip.simulated, !trip.interrupted, (trip.last.speed == 0 || trip.endReason == .phoneStop),
              UserDefaults.standard.bool(forKey: "tripAlerts") else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = "Trip health report ready"
        content.body = !trip.hasOBD ? "Were you the driver, a passenger or on transit? Review your trip." : trip.partial && !trip.continuousToLastReading ? "Monitoring was incomplete. Review the available readings." : trip.overall
        try? await center.add(UNNotificationRequest(identifier: trip.id.uuidString, content: content, trigger: nil))
    }
}

@Observable
final class TripMonitor {
    // A local history namespace, never a registered vehicle or a VIN.
    static let personalID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    private let gps = TripGPS()
    private var phoneEnabled = false
    private weak var adapter: AdapterSessionManager?
    private var vehicleName = ""
    var monitoringLocation: String { gps.accessLabel }
    var backgroundLocation: Bool { gps.permission == .authorizedAlways }
    var canUpgradeLocation: Bool { gps.permission == .authorizedWhenInUse }
    var preciseLocation: Bool { gps.preciseAccess }
    var recordingOBD: Bool { session.active?.hasOBD == true && session.active?.interrupted == false }
    var recordingPhone: Bool { session.active?.phone != nil && phoneEnabled }
    var locationSummary: String {
        "Location • " + gps.accessLabel + (gps.preciseAccess ? " • Precise" : " • Approximate")
    }
    func requestBackground() { gps.requestBackground() }
    func configurePhone(_ enabled: Bool) {
        phoneEnabled = enabled && !loadedMock && loadedID != nil
        if !phoneEnabled { session.phoneCandidate = nil }
        updateGPS()
    }

    func receiveLocation(_ fix: CLLocation, now: Date = .now) {
        guard let id = loadedID, pending == nil, !loadedMock else { return }
        if let trip = session.active, trip.interrupted, trip.phone == nil,
           now.timeIntervalSince(trip.last.time) >= session.lossDelay {
            expire(at: now)
            guard pending == nil else { return }
        }
        if phoneEnabled, let finished = session.phoneDeadline(at: now) {
            pending = finished
            saveCheckpoint()
            guard pending == nil else { return }
        }
        if let active = session.active, var log = active.diagnostics {
            log.fixes += 1
            if samplingBackground == true { log.backgroundFixes += 1 }
            if !(0...75).contains(fix.speed) || fix.speedAccuracy > 5 { log.invalidSpeed += 1 }
            session.active?.diagnostics = log
        }
        guard phoneEnabled else {
            if routesEnabled {
                session.active?.appendLocation(fix, now: now, duringPause: true)
                if now.timeIntervalSince(checkpoint) >= 30 { saveCheckpoint() }
            }
            return
        }
        let previous = session.active?.id
        session.locate(fix, now: now, activity: gps.activity, vehicle: id, name: vehicleName,
                       storeRoute: routesEnabled, background: samplingBackground)
        if previous == nil && session.active != nil { adapter?.wakeMonitor() }
        updateGPS()
        if let finished = session.phoneDeadline(at: now) {
            pending = finished
            status = "Waiting for movement"
            updateGPS()
        }
        if pending != nil || previous != session.active?.id || now.timeIntervalSince(checkpoint) >= 30 {
            saveCheckpoint()
        }
    }
    private var routesEnabled = false
    func configureRoutes(_ enabled: Bool) {
        routesEnabled = enabled
        gps.failure = { [weak self] code in
            self?.session.active?.diagnostics?.failures += 1
            self?.session.active?.diagnostics?.lastLocationError = code
        }
        gps.receive = { [weak self] fix in self?.receiveLocation(fix) }
        updateGPS()
    }
    private func updateGPS() {
        let recording = session.active?.simulated == false
        let active = recording || (session.candidate != nil && !loadedMock) || session.phoneCandidate != nil
        gps.configure(enabled: routesEnabled || phoneEnabled, active: active, detect: phoneEnabled)
        if recording {
            session.active?.routeStatus = routesEnabled ? gps.routeStatus : .disabled
            var log = session.active?.diagnostics ?? TripDiagnostics()
            log.authorization = gps.accessLabel
            log.precise = gps.preciseAccess
            log.phoneDetection = phoneEnabled
            log.routeEnabled = routesEnabled
            session.active?.diagnostics = log
        }
    }
    var scenePhase: ScenePhase = .inactive
    private var foreground: Bool { scenePhase == .active }
    var samplingBackground: Bool? {
        // Temporary interruptions (Control Center, permission sheets) are ambiguous.
        if scenePhase == .background { return true }
        return foreground ? false : nil
    }
    private var adapterStatus = "Waiting for movement"
    private var saveFailed = false
    var status: String {
        get {
            if saveFailed { return "Trip save failed. Check available storage." }
            if let trip = session.active, trip.phone != nil {
                return !trip.interrupted && trip.hasOBD ? "Recording • GPS + OBD" : "Recording • Phone"
            }
            if phoneEnabled && session.active == nil {
                return gps.routeStatus == .permissionNeeded ? "Allow location access for phone trips" : "Waiting for vehicle travel"
            }
            return adapterStatus
        }
        set { adapterStatus = newValue }
    }
    var lastReading: Date? { session.active?.latestEvidence }
    var interruptedID: UUID? { session.active?.phone == nil && session.active?.interrupted == true ? session.active?.id : nil }
    var endingAfterStop: Bool { session.active?.shutdownCandidate == true && interruptedID != nil }
    var deadline: Date? { lastReading?.addingTimeInterval(session.lossDelay) }

    // Independent of adapter requests, which may be suspended or waiting for a reply.
    func checkDeadline(at now: Date = .now) {
        if saveFailed { saveCheckpoint() }
        guard let lastReading, now.timeIntervalSince(lastReading) >= session.sampleLimit else { return }
        expire(at: now)
    }

    func finishInterrupted(_ id: UUID) {
        guard interruptedID == id else { return }
        pending = session.close(reason: .readingsLost)
        updateGPS()
        saveCheckpoint()
    }

    static func identityProblem(_ reported: String?, expected: String) -> String? {
        guard let id = reported?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
              id.range(of: "^[A-HJ-NPR-Z0-9]{17}$", options: .regularExpression) != nil else {
            return "Vehicle VIN unavailable. Waiting for the car to respond."
        }
        return id == expected ? nil : "Different vehicle VIN detected. Recording paused."
    }
    private static let units = [
        "vehicleSpeed": "km/h", "engineRPM": "rpm", "coolantTemperature": "°C",
        "controlModuleVoltage": "V", "engineLoad": "%", "shortTermFuelTrim": "%",
        "longTermFuelTrim": "%", "throttlePosition": "%", "engineFuelRate": "L/h", "massAirFlow": "g/s"
    ]
    private var session = TripSession()
    private var checkpoint = Date.distantPast
    private var context: ModelContext?
    private var loadedID: UUID?
    private var pending: Trip?
    private var loadedMock = false
    private var generation = 0
    private var seeded = false
    private var parkedDeparture: DepartureEvidence?

    private func discardParkedDeparture() {
        parkedDeparture = nil
    }

    func forget() {
        discardParkedDeparture()
        configurePhone(false)
        configureRoutes(false)
        generation += 1
        loadedID = nil
        session = TripSession()
        context = nil
        pending = nil
        seeded = false
        saveFailed = false
    }

    func saveCheckpoint() {
        guard let context, let trip = pending ?? session.active else { return }
        do {
            let saved = try TripRecord.save(trip, in: context)
            pending = nil
            saveFailed = false
            checkpoint = .now
            if saved && trip.finished { Task { await TripAlerts.send(trip) } }
        } catch {
            saveFailed = true
        }
    }

    func pauseForDiagnostics() {
        session.active?.diagnostics?.manualSessions += 1
        pause()
    }

    func pause() {
        defer { updateGPS() }
        discardParkedDeparture()
        session.candidate = nil
        if let active = session.active, !active.interrupted {
            if active.hasOBD { session.active?.diagnostics?.adapterGaps += 1 }
            _ = session.gap(at: active.last.time)
            saveCheckpoint()
        }
    }

    private func expire(at now: Date = .now) {
        pause()
        if let trip = session.gap(at: now) {
            updateGPS()
            pending = trip
            status = "Waiting for movement"
            saveCheckpoint()
        }
    }

    func run(vehicle: VehicleProfileEntity?, integration: VehicleIntegration,
             container: ModelContainer, enabled: Bool, blocked: Bool, simulated: Bool, seedDemo: Bool = false) async {
        guard !Task.isCancelled else { return }
        generation += 1
        let token = generation
        defer {
            if generation == token { pause() }
        }
        let id = vehicle?.id ?? Self.personalID
        let name = vehicle.map { [$0.modelYear, $0.make, $0.variant.isEmpty ? $0.model : $0.variant].joined(separator: " ") } ?? "Phone trip"
        if loadedID != id || simulated != loadedMock {
            discardParkedDeparture()
            pause()
            if let old = session.close(reason: .vehicleChanged) { pending = old }
            saveCheckpoint()
            guard pending == nil else { return }
            loadedID = nil
            seeded = false
            context = ModelContext(container)
            guard let context else { return }
            do {
                session = TripSession(active: try TripRecord.restore(id, simulated: simulated, in: context))
                loadedID = id
                loadedMock = simulated
                pending = nil
                expire()
            } catch { status = "Trip recovery failed"; return }
        }
        #if DEBUG
        if simulated && seedDemo, let context {
            guard id != Self.personalID, !seeded else { return }
            seeded = true
            do { try Self.simulate(id, name, context) } catch { status = "Simulation failed" }
            return
        }
        #endif
        // Scripted adapter sessions use the same pipeline only when explicitly enabled.
        if simulated && !enabled { status = "Mock adapter • Monitoring disabled"; return }
        guard enabled else {
            configurePhone(false)
            configureRoutes(false)
            integration.sessionManager.stopReconnecting()
            pause()
            if let trip = session.close(reason: .monitoringDisabled) { pending = trip; saveCheckpoint() }
            status = "Enable automatic trips in Settings"
            return
        }
        vehicleName = name
        configurePhone(!simulated && UserDefaults.standard.bool(forKey: "phoneTrips"))
        configureRoutes(!simulated && UserDefaults.standard.bool(forKey: "tripRoutes"))
        guard let vehicle else {
            status = phoneEnabled ? "Waiting for vehicle travel" : "Enable iPhone detection in Settings"
            return
        }
        let manager = integration.sessionManager
        adapter = manager
        if !blocked && vehicle.vin.count == 17 { manager.resumeAdapter(for: id) }
        let reader = integration.liveDataReader
        let fuelReader = reader as? any TripFuelReading
        var plan = TripFuelPlan()
        var nextTank = Date.distantPast
        var signals = [LiveDataSignal]()
        var nextCodes = Date.distantPast
        let vin = vehicle.vin.uppercased()
        let combustion = ["gasoline", "diesel"].contains(vehicle.fuelType.lowercased())
        var verifiedGeneration: Int?
        var garageAttemptedGeneration: Int?
        var rotation = 0
        while !Task.isCancelled && generation == token {
            if verifiedGeneration != manager.connectionGeneration {
                signals = []
                discardParkedDeparture()
            }
            if let last = session.active?.last.time, !signals.isEmpty,
               Date.now.timeIntervalSince(last) > session.sampleLimit {
                signals = []
                expire()
            }
            if pending != nil { saveCheckpoint() }
            if pending != nil || blocked || vin.count != 17 {
                discardParkedDeparture()
                expire()
                if blocked { status = "Paused for diagnostics" }
                if vin.count != 17 { status = "A verified VIN is required" }
                try? await Task.sleep(for: .seconds(5))
                continue
            }
            if !manager.connectionState.isReadyForScan || verifiedGeneration != manager.connectionGeneration {
                pause()
            }
            // Keep trying to recover an idling vehicle. Only defer a new handshake
            // when both RPM and speed were already zero.
            if endingAfterStop && session.active?.last.rpm == 0 {
                expire()
                signals = []
                if endingAfterStop { status = "Stopped • Finishing trip" }
                try? await Task.sleep(for: .seconds(5))
                continue
            }
            do {
                if !manager.connectionState.isReadyForScan {
                    expire()
                    signals = []
                    // Reattach by identifier before considering foreground-only discovery.
                    manager.resumeAdapter(for: id)
                    if let issue = manager.bluetoothIssue {
                        status = issue
                        await manager.waitForAdapter(upTo: .seconds(30))
                        continue
                    }
                    if manager.startingBluetooth && manager.hasBinding(for: id) {
                        status = "Preparing Bluetooth"
                        await manager.waitForAdapter(upTo: .seconds(5))
                        continue
                    }
                    if manager.connectionState == .searching {
                        status = "Waiting for adapter"
                        await manager.waitForAdapter(upTo: .seconds(15))
                        continue
                    }
                    let linked: Bool = if case .connected = manager.connectionState { true } else { false }
                    guard foreground || linked else {
                        status = "Open CarPal to reconnect"
                        await manager.waitForAdapter(upTo: .seconds(5))
                        continue
                    }
                    status = "Connecting to adapter"
                    try await manager.prepareConnection()
                }
                if signals.isEmpty {
                    let connection = manager.connectionGeneration
                    let identity = try await integration.identityReader.readVehicleIdentity()
                    try Task.checkCancellation()
                    guard generation == token, connection == manager.connectionGeneration else { continue }
                    if let problem = Self.identityProblem(identity.vin, expected: vin) {
                        discardParkedDeparture()
                        expire()
                        status = problem
                        await manager.waitForAdapter(upTo: .seconds(30))
                        continue
                    }
                    let available = try await reader.readLiveDataManifest().signals.filter {
                        Self.units[$0.id] == $0.unit
                    }
                    guard !available.isEmpty && (session.active?.phone != nil || available.contains(where: { $0.id == "vehicleSpeed" })) else {
                        expire()
                        status = "Vehicle speed unavailable"
                        await manager.waitForAdapter(upTo: .seconds(60))
                        continue
                    }
                    try Task.checkCancellation()
                    guard connection == manager.connectionGeneration, generation == token else { continue }
                    plan = try await fuelReader?.fuelPlan(
                        profileGasoline: vehicle.fuelType.lowercased() == "gasoline",
                        direct: available.contains { $0.id == "engineFuelRate" }
                    ) ?? TripFuelPlan()
                    nextTank = .distantPast
                    guard connection == manager.connectionGeneration, generation == token else { continue }
                    manager.rememberVerifiedAdapter(for: id)
                    manager.resumeAdapter(for: id)
                    verifiedGeneration = connection
                    signals = available
                }
                guard let speed = signals.first(where: { $0.id == "vehicleSpeed" }) ?? signals.first else { continue }
                let monitoring = session.active != nil
                let initial = try? await reader.readLiveDataSample(for: speed)
                let background = samplingBackground
                let timestamp = initial?.recordedAt ?? .now
                var values = [String: Double]()
                if let value = initial?.value, value.isFinite, speed.id != "vehicleSpeed" || value >= 0 {
                    values[speed.id] = value
                }
                if !monitoring && values["vehicleSpeed"] == nil { discardParkedDeparture() }
                // An idle, verified foreground session can collect Garage data once.
                // A moving car or an active trip always keeps the normal sampling cadence.
                if !monitoring, values["vehicleSpeed"] == 0, foreground,
                   let connection = verifiedGeneration, garageAttemptedGeneration != connection,
                   let garageReader = reader as? StandardOBDDiagnosticService {
                    garageAttemptedGeneration = connection
                    if let replies = try? await garageReader.readGarageSamples() {
                        try Task.checkCancellation()
                        guard generation == token, connection == manager.connectionGeneration,
                              manager.connectionState.isReadyForScan, session.active == nil else { continue }
                        if let context { try? GarageReadings.save(replies, vehicle: id, simulated: simulated, context: context) }
                    }
                    // The idle speed sample may have aged during these optional requests.
                    // Begin the next iteration with a new regular monitoring sample.
                    continue
                }
                var observation = FuelObservation(type: plan.type)
                var scheduledExtra: String?
                var rotationWidth: Int?
                var parkedRuntime: Int?
                // Capture movement before slow auxiliary reads. Rotate secondary PIDs within a short budget.
                let driving = monitoring || (values["vehicleSpeed"] ?? 0) > 0
                let parkedReader = reader as? StandardOBDDiagnosticService
                let parked = !driving && combustion && values["vehicleSpeed"] == 0 && parkedReader != nil
                if driving || parked {
                    // 019D must follow speed within one second, before auxiliary reads.
                    if plan.flow, let fuelReader {
                        let reply = try await fuelReader.readFuelPID(0x9D)
                        observation.profileGasoline = plan.type == nil ? plan.profileGasoline : nil
                        observation.capture(reply, delay: Date.now.timeIntervalSince(timestamp))
                    }
                    if parked {
                        parkedRuntime = try? await parkedReader?.readEngineRuntimeSeconds()
                    }
                    let fuelSignal = signals.contains { $0.id == "engineFuelRate" } ? "engineFuelRate" : "massAirFlow"
                    let core = ["engineRPM", "coolantTemperature", fuelSignal]
                    let extras = signals.filter { !core.contains($0.id) && $0.id != speed.id }
                    var sweep = signals.filter { core.contains($0.id) && $0.id != speed.id && (driving || $0.id != "massAirFlow") }
                    if driving, !extras.isEmpty {
                        let extra = extras[rotation % extras.count]
                        scheduledExtra = extra.id
                        rotationWidth = extras.count
                        sweep.append(extra)
                        rotation += 1
                    }
                    for signal in sweep {
                        try Task.checkCancellation()
                        if Date.now.timeIntervalSince(timestamp) > 6 { break }
                        if let reading = try? await reader.readLiveDataSample(for: signal), reading.value.isFinite {
                            values[signal.id] = reading.value
                        }
                    }
                    if driving, plan.tank, let fuelReader, Date.now >= nextTank, Date.now.timeIntervalSince(timestamp) < 5 {
                        let tank = try await fuelReader.readFuelPID(0x2F)
                        if tank.received, Set(tank.payloads).count == 1, let hex = tank.payloads.first {
                            observation.tank = UInt8(hex, radix: 16)
                            observation.tankDelay = Date.now.timeIntervalSince(timestamp)
                        }
                        nextTank = Date.now.addingTimeInterval(60)
                    }
                }
                try Task.checkCancellation()
                guard generation == token else { return }
                guard manager.connectionState.isReadyForScan, verifiedGeneration == manager.connectionGeneration,
                      !values.isEmpty, monitoring || values["vehicleSpeed"] != nil else { throw DiagnosticCapabilityError.unsupported }
                guard pending == nil, Date.now.timeIntervalSince(timestamp) <= session.sampleLimit else { continue }
                let wasActive = session.active != nil
                let previouslyStopped = session.active?.shutdownCandidate
                var frame = TripFrame(time: timestamp, values: values, scheduledExtra: scheduledExtra, rotationWidth: rotationWidth)
                if observation.type != nil || observation.tank != nil || observation.outcome != nil {
                    frame.fuelObservation = observation
                }
                if !monitoring, session.active == nil, frame.speed == 0 {
                    if let parkedRuntime, (frame.rpm ?? 0) > 0,
                       Date.now.timeIntervalSince(timestamp) <= 10 {
                        // Constant-size accumulator preserves the start even on long warm-ups.
                        if parkedDeparture?.append(frame, runtime: parkedRuntime) != true {
                            parkedDeparture = DepartureEvidence(frame: frame, runtime: parkedRuntime)
                        }
                    } else {
                        discardParkedDeparture()
                    }
                }
                pending = session.receive(frame, vehicle: id, name: name, simulated: simulated,
                                          combustion: combustion, background: background)
                if (!wasActive || parkedDeparture != nil), session.active != nil {
                    if let parkedDeparture, let departure = session.active?.start,
                       departure > parkedDeparture.lastObservedAt,
                       departure.timeIntervalSince(parkedDeparture.lastObservedAt) <= 10 {
                        session.active?.preDeparture = parkedDeparture
                    }
                    discardParkedDeparture()
                }
                if !simulated, session.active?.vehicleID == id {
                    session.active?.diagnostics?.airflowAdvertised = signals.contains { $0.id == "massAirFlow" }
                    session.active?.diagnostics?.fuelRateAdvertised = signals.contains { $0.id == "engineFuelRate" }
                }
                updateGPS()
                if pending != nil || !wasActive || previouslyStopped != session.active?.shutdownCandidate || Date.now.timeIntervalSince(checkpoint) >= 30 {
                    saveCheckpoint()
                }
                if pending == nil {
                    status = session.active == nil ? "Waiting for movement" : "Recording trip"
                }
                if session.active == nil {
                    nextCodes = .distantPast
                } else if session.stopped == nil && Date.now >= nextCodes {
                    let recordingID = session.active?.id
                    let codes = try? await integration.troubleCodeReader.readTroubleCodes()
                    try Task.checkCancellation()
                    guard generation == token else { return }
                    if let codes, session.active?.id == recordingID, manager.connectionState.isReadyForScan, verifiedGeneration == manager.connectionGeneration {
                        session.active?.recordCodes(codes, at: .now)
                        saveCheckpoint()
                    }
                    // Share the existing serial diagnostic service and cadence.
                    if session.active?.id == recordingID, manager.connectionState.isReadyForScan,
                       verifiedGeneration == manager.connectionGeneration {
                        let check = try? await integration.readinessReader.readReadiness()
                        try Task.checkCancellation()
                        guard generation == token else { return }
                        if let check, session.active?.id == recordingID, manager.connectionState.isReadyForScan,
                           verifiedGeneration == manager.connectionGeneration {
                            session.active?.observeReadiness(check, at: .now)
                            saveCheckpoint()
                        }
                    }
                    nextCodes = Date.now.addingTimeInterval(120)
                }
                let slow = (values["vehicleSpeed"] ?? 100) < 15
                try await Task.sleep(for: .seconds(monitoring ? (slow ? 2 : 4) : parkedDeparture != nil ? 3 : 6))
            } catch {
                if Task.isCancelled || generation != token { return }
                signals = []
                discardParkedDeparture()
                expire()
                status = endingAfterStop ? "Stopped • Finishing trip" : "Waiting for adapter readings"
                await manager.waitForAdapter(upTo: .seconds(15))
            }
        }
    }

    #if DEBUG
    static func simulate(_ id: UUID, _ name: String, _ context: ModelContext) throws {
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-garageWeeklyFixture"), args.indices.contains(flag + 1) {
            try simulateGarageWeek(id, name, context, scenario: args[flag + 1])
            return
        }
        if args.contains("-simulateWarmup") {
            let start = Date.now.addingTimeInterval(-1500)
            FuelCard.seedPrice(id, start: start.addingTimeInterval(-60), priced: true)
            var trip = Trip(id: UUID(), vehicleID: id, name: name, simulated: true, start: start,
                            last: TripFrame(time: start, values: [:]))
            for t in stride(from: -125, through: 1200, by: 5) {
                let parked = t < 0 || (420...660).contains(t)
                let temp = min(88, 18 + Double(t) * 62 / 360)
                let values = ["vehicleSpeed": parked ? 0.0 : 48, "engineRPM": parked ? 900 : 1600,
                              "coolantTemperature": temp, "engineFuelRate": parked ? 0.9 : 6.5]
                let frame = TripFrame(time: start.addingTimeInterval(Double(t)), values: values)
                if t == -125 { trip.preDeparture = DepartureEvidence(frame: frame, runtime: 8) }
                else if t < 0 { _ = trip.preDeparture?.append(frame, runtime: 133 + t) }
                else { trip.record(frame) }
            }
            trip.finish(incomplete: false)
            try TripRecord.save(trip, in: context)
            return
        }
        if args.contains("-simulate019D") {
            let start = Date.now.addingTimeInterval(-1800)
            let partial = args.contains("-fuelGap")
            FuelCard.seedPrice(id, start: start.addingTimeInterval(-3600), priced: args.contains("-fuelPriced"))
            if !partial {
                try simulateFlow(id, name, context, start: start.addingTimeInterval(-3600), partial: true)
            }
            try simulateFlow(id, name, context, start: start, partial: partial)
            return
        }
        let start = Date.now.addingTimeInterval(-120)
        if ProcessInfo.processInfo.arguments.contains("-simulateInsights") {
            try simulateHistory(id, name, context)
        }
        if ProcessInfo.processInfo.arguments.contains("-simulateBaseline") {
            let midnight = Calendar.current.startOfDay(for: start)
            for age in [9, 14, 21, 26] {
                let earlier = midnight.addingTimeInterval(-Double(age) * 86400)
                let query = FetchDescriptor<TripRecord>(predicate: #Predicate {
                    $0.vehicleID == id && $0.simulated && $0.start == earlier
                })
                if try context.fetchCount(query) == 0 {
                    try simulateDrive(id, name, context, start: earlier, baseline: true)
                }
            }
        }
        try simulateDrive(id, name, context, start: start, baseline: false)
    }

    /// Isolated, fictional milestone fixture. Current-week dates stay inside the local calendar week.
    private static func simulateGarageWeek(_ id: UUID, _ name: String, _ context: ModelContext,
                                           scenario: String) throws {
        let calendar = Calendar.current
        let now = Date.now
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return }
        let older = calendar.date(byAdding: .day, value: -4, to: week)!
        try simulateGarageWeekDrive(id, name, context, start: older, duration: 720, km: 12, fuel: nil)
        guard scenario != "W04" else {
            FuelCard.seedPrices(id, prices: [])
            return
        }
        let available = now.timeIntervalSince(week)
        let duration = min(1680, available / 4)
        guard duration >= 1 else { return }
        let spacing = max(0, available - duration - 0.5) / 2
        let dates = (0..<3).map { week.addingTimeInterval(Double($0) * spacing) }
        for (index, date) in dates.enumerated() {
            let missing = scenario == "W05" || (scenario == "W02" && index == 1)
            let provisional = scenario == "W08" || (scenario == "W09" && index == 2)
            try simulateGarageWeekDrive(id, name, context, start: date, duration: duration, km: 28,
                                        fuel: missing ? nil : provisional ? .provisional : .direct)
        }
        let secondDay = calendar.startOfDay(for: dates[1])
        let firstDay = calendar.startOfDay(for: dates[0])
        // For early-week testing on the same day, the fixture records an exact effective instant.
        let effective = scenario == "W03" ? (firstDay == secondDay ? dates[1] : secondDay) : firstDay
        FuelCard.seedPrices(id, prices: [FuelPrice(effective: effective, cadPerLitre: 1.60)])
    }

    private enum GarageWeekFuel { case direct, provisional }

    private static func simulateGarageWeekDrive(_ id: UUID, _ name: String, _ context: ModelContext,
                                                start: Date, duration: TimeInterval, km: Double,
                                                fuel: GarageWeekFuel?) throws {
        var trip = Trip(id: UUID(), vehicleID: id, name: name, simulated: true, start: start,
                        last: TripFrame(time: start, values: [:]))
        trip.role = .driver
        let speed = min(255, km * 3600 / duration)
        let steps = max(1, Int(ceil(duration / 10)))
        for index in 0...steps {
            var values = ["vehicleSpeed": speed, "engineRPM": 1600.0]
            var reading = FuelObservation(type: 1)
            if fuel == .direct {
                values["engineFuelRate"] = 2.8 * 3600 / duration
            } else if fuel == .provisional {
                // For a 28-minute drive, 28 interior samples at count 60 and the rest
                // at count 61 integrate to exactly 2.80 litres.
                let word = String(format: "%04X", index > 0 && index <= 28 ? 60 : 61)
                reading.capture(.init(pid: 0x9D, command: "019D", outcome: .received,
                                      payloads: [word + word]), delay: 0.1)
            }
            trip.record(TripFrame(time: start.addingTimeInterval(duration * Double(index) / Double(steps)),
                                  values: values, fuelObservation: reading))
        }
        // The fixture stores the expected aggregate for a short first day of the local week.
        // Normal acquisition and integration are exercised by the existing fuel fixtures.
        if km == 28 && duration < 1680 {
            trip.distance = km
            if let fuel {
                trip.fuel = FuelTotals(provisional: fuel == .provisional ? true : nil, litres: 2.8,
                                       km: km, seconds: duration)
            }
        }
        trip.finish(incomplete: false)
        try TripRecord.save(trip, in: context)
    }

    private static func simulateFlow(_ id: UUID, _ name: String, _ context: ModelContext,
                                     start: Date, partial: Bool) throws {
        let args = ProcessInfo.processInfo.arguments
        var trip = Trip(id: UUID(), vehicleID: id, name: name, simulated: true, start: start,
                        last: TripFrame(time: start, values: [:]))
        trip.role = .driver
        for i in 0...180 {
            var values = ["vehicleSpeed": 48.0, "engineRPM": 1600, "massAirFlow": 12.1]
            var reading = FuelObservation(type: 1)
            if args.contains("-fuelDirect") {
                values["engineFuelRate"] = i % 5 < 3 ? 4.10 : 4.05
            } else {
                if i == 174 { reading.tank = 91 }
                let missing = args.contains("-fuelUnavailable") || (partial && i > 90)
                let word = String(format: "%04X", 41 + (i % 30 < 11 ? 1 : 0))
                reading.capture(.init(pid: 0x9D, command: "019D", outcome: missing ? .noData : .received,
                                      payloads: missing ? [] : [word + word]), delay: 0.1)
            }
            let frame = TripFrame(time: start.addingTimeInterval(Double(i * 10)), values: values,
                                  fuelObservation: reading)
            trip.record(frame)
        }
        trip.finish(incomplete: false)
        try TripRecord.save(trip, in: context)
    }

    private static func simulateHistory(_ id: UUID, _ name: String, _ context: ModelContext) throws {
        let calendar = Calendar.current
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return }
        for age in [2, 4, 7, 9, 13, 16, 20, 23, 32, 35, 40, 43, 48, 50, 54, 58] {
            guard let day = calendar.date(byAdding: .day, value: -age, to: week) else { continue }
            let start = day.addingTimeInterval(8 * 3600)
            let query = FetchDescriptor<TripRecord>(predicate: #Predicate {
                $0.vehicleID == id && $0.simulated && $0.start == start
            })
            guard try context.fetchCount(query) == 0 else { continue }
            let steps = age <= 30 && age.isMultiple(of: 2) ? 96 : 180
            var trip = Trip(id: UUID(), vehicleID: id, name: name, simulated: true,
                            start: start, last: TripFrame(time: start, values: [:]))
            trip.role = .driver
            for step in 0...steps {
                let stopped = (36...48).contains(step)
                trip.record(TripFrame(time: start.addingTimeInterval(Double(step * 5)),
                                      values: ["vehicleSpeed": stopped ? 0 : 45,
                                               "engineRPM": stopped ? 800 : 1700]))
            }
            if steps == 96 {
                trip.route = (0...48).map { i in
                    RoutePoint(time: start.addingTimeInterval(Double(i * 10)),
                               latitude: 43.65 + Double(i) * 0.00097, longitude: -79.40)
                }
            }
            trip.codeChecks = 1
            if [4, 9, 16].contains(age) {
                trip.events.append(TripEvent(time: trip.last.time, region: .emissions,
                    evidence: "P0420 · Confirmed — Simulated reading", action: "Review the stored warning."))
            }
            trip.finish(incomplete: false)
            try TripRecord.save(trip, in: context)
        }
    }

    private static func simulateDrive(_ id: UUID, _ name: String, _ context: ModelContext,
                                      start: Date, baseline: Bool) throws {
        var demo = TripSession(stopDelay: 15)
        for i in 0...24 {
            let moving = i < 21
            var readings: [String: Double] = [
                "vehicleSpeed": moving ? Double(25 + i) : 0, "engineRPM": moving ? 1800 : 0,
                "controlModuleVoltage": baseline ? 14.1 : (i.isMultiple(of: 2) ? 13.7 : 13.8),
                "coolantTemperature": baseline ? 80 : ((12...16).contains(i) ? 113 : Double(75 + i))]
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-simulateStop"), moving {
                readings["vehicleSpeed"] = (4...7).contains(i) || (10...15).contains(i) ? 0 : 8
            }
            if arguments.contains("-simulateHabits") && i == 8 { readings["vehicleSpeed"] = 90 }
            if arguments.contains("-simulateFuel") && !(arguments.contains("-fuelGap") && (8...11).contains(i)) {
                readings["engineFuelRate"] = moving ? 4.8 : 0
            }
            let frame = TripFrame(time: start.addingTimeInterval(Double(i * 5)), values: readings)
            if var trip = demo.receive(frame, vehicle: id, name: name, simulated: true, combustion: true) {
                if arguments.contains("-legacyHabits") {
                    trip.habits = nil
                    trip.role = .driver
                    if arguments.contains("-sparseHabits") {
                        trip.frames = trip.frames.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
                    } else {
                        trip.frames.removeAll { $0.time.timeIntervalSince(start) < 15 }
                    }
                }
                let stops = arguments.contains("-simulateStop")
                trip.route = (0...21).filter { !stops || [0, 1, 9, 16, 17, 18, 19, 20, 21].contains($0) }.map { index in
                    let step = stops && index >= 16 ? Double(index - 7) + 0.3 : Double(index)
                    return RoutePoint(time: start.addingTimeInterval(Double(index) * 5),
                                      latitude: 43.650 + min(step, 10) * 0.00043,
                                      longitude: -79.40 + max(0, step - 10) * 0.0006)
                }
                try TripRecord.save(trip, in: context)
            }
        }
    }
    #endif
}
