import UserNotifications
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var store: VehicleProfileStore?
    @State private var historyStore: ScanHistoryStore?
    @State private var loadError: String?

    var body: some View {
        Group {
            if let store, let historyStore {
                VehicleAppFlow(store: store, historyStore: historyStore)
            } else if let loadError {
                ContentUnavailableView(
                    "Vehicle data unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
            } else {
                ProgressView("Opening your garage...")
                    .task {
                        loadStore()
                    }
            }
        }
    }

    private func loadStore() {
        guard store == nil else {
            return
        }

        let store = VehicleProfileStore(modelContext: modelContext)
        let historyStore = ScanHistoryStore(modelContext: modelContext)

        do {
            try store.load()
            self.store = store
            self.historyStore = historyStore
        } catch {
            loadError = "CarPal could not load the saved vehicle. \(error.localizedDescription)"
        }
    }
}

private struct VehicleAppFlow: View {
    @Bindable var store: VehicleProfileStore
    @Bindable var historyStore: ScanHistoryStore

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @State private var monitor = TripMonitor()
    @AppStorage("automaticTrips") private var automatic = false
    @AppStorage("phoneTrips") private var phoneEnabled = false
    private var simulated: Bool { DebugLaunchConfiguration.usesMockAdapter }
    @State private var checkingCapabilities = false
    private struct GarageConnection: Equatable {
        let generation: Int
        let vehicleID: UUID
        let vin: String
    }

    @State private var verifiedGarageConnection: GarageConnection?
    @State private var attemptedGarageConnection: GarageConnection?
    private var blocked: Bool {
        checkingCapabilities || path.contains { [.liveData, .troubleCodes, .mode06, .freezeFrame, .readiness].contains($0) }
    }

    @State private var path: [VehicleAppRoute] = []
    @State private var showsSettings = false
    @State private var monitoringPage: MonitoringPage?
    private var tireDemo: Bool {
        DebugLaunchConfiguration.usesMockAdapter && DebugLaunchConfiguration.mockScenario == .lowTirePressure
    }
    @State private var showsEditVehicle = false
    @State private var vehicleIntegration = DebugLaunchConfiguration.usesMockAdapter
        ? VehicleIntegration.scripted(scenario: DebugLaunchConfiguration.mockScenario)
        : VehicleIntegration.live()
    private let identificationClient = VehicleIdentificationConfiguration.client(
        usesScriptedAdapter: DebugLaunchConfiguration.usesMockAdapter
    )

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let vehicle = store.vehicle {
                    VehicleHomeView(
                        vehicle: vehicle.draft,
                        adapterState: adapterState,
                        bluetoothIssue: vehicleIntegration.sessionManager.bluetoothIssue,
                        readiness: monitor.readiness(manager: vehicleIntegration.sessionManager, vehicle: vehicle.id,
                                                      automatic: automatic, simulated: simulated, phoneEnabled: phoneEnabled),
                        onMonitoring: { monitoringPage = .status },
                        tireDemo: tireDemo,
                        vehicleID: vehicle.id,
                        simulated: simulated,
                        onCheckAdapter: checkAdapterConnection,
                        onEdit: { showsEditVehicle = true },
                        onTrips: { path.append(.trips) },
                        onTroubleCodes: { openDiagnosticTool(.troubleCodes) },
                        onReadiness: { openDiagnosticTool(.readiness) },
                        onFreezeFrame: { openDiagnosticTool(.freezeFrame) },
                        onCapabilities: { openDiagnosticTool(.capabilities) },
                        onLiveData: { openDiagnosticTool(.liveData) },
                        onMode06: { openDiagnosticTool(.mode06) },
                        onSettings: { showsSettings = true }
                    )
                } else {
                    VehicleRegistrationView(
                        store: store,
                        integration: vehicleIntegration,
                        identificationClient: identificationClient
                    )
                    .toolbar {
                        Button { path.append(.trips) } label: { Label("Trip History", systemImage: "road.lanes") }
                        Button { showsSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                    }
                }
            }
            .navigationDestination(for: VehicleAppRoute.self) { route in
                destination(for: route)
            }
        }
        .task(id: "\(store.vehicle?.id.uuidString ?? "")-\(store.vehicle?.vin ?? "")-\(store.vehicle?.fuelType ?? "")-\(automatic)-\(blocked)-\(vehicleIntegration.sessionManager.pairingRevision)") {
            await monitor.run(vehicle: store.vehicle, integration: vehicleIntegration, container: context.container,
                              enabled: automatic && !simulated, blocked: blocked, simulated: simulated,
                              seedDemo: ProcessInfo.processInfo.arguments.contains("-simulateTrip"))
        }
        .task(id: "\(verifiedGarageConnection?.generation ?? -1)-\(verifiedGarageConnection?.vehicleID.uuidString ?? "")-\(verifiedGarageConnection?.vin ?? "")-\(store.vehicle?.id.uuidString ?? "")-\(store.vehicle?.vin ?? "")-\(automatic)-\(path.isEmpty)-\(phase)-\(adapterState.isReadyForScan)") {
            guard let vehicle = store.vehicle, let connection = verifiedGarageConnection,
                  connection.vehicleID == vehicle.id, connection.vin == vehicle.vin,
                  !automatic, path.isEmpty, phase == .active, adapterState.isReadyForScan,
                  connection.generation == vehicleIntegration.sessionManager.connectionGeneration,
                  let reader = vehicleIntegration.liveDataReader as? StandardOBDDiagnosticService else { return }
            // A connection verified while idle permits one bounded refresh. Never queue
            // behind the trip recorder or a diagnostic tool.
            guard attemptedGarageConnection != connection else { return }
            attemptedGarageConnection = connection
            if let replies = try? await reader.readGarageSamples(),
               !Task.isCancelled, !automatic, path.isEmpty, phase == .active,
               connection.generation == vehicleIntegration.sessionManager.connectionGeneration,
               adapterState.isReadyForScan, store.vehicle?.id == connection.vehicleID,
               store.vehicle?.vin == connection.vin {
                try? GarageReadings.save(replies, vehicle: vehicle.id, simulated: simulated, context: context)
            }
        }
        .task(id: monitor.lastReading) {
            guard let last = monitor.lastReading else { return }
            while !Task.isCancelled && monitor.lastReading == last {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                monitor.checkDeadline()
            }
        }
        .onChange(of: store.vehicle?.id) { previous, current in
            // VehicleAppFlow is mounted after the existing profile is loaded.
            // Only a successful registration transitions from an empty garage.
            if previous == nil, current != nil { monitoringPage = .setup }
            if current == nil { monitoringPage = nil }
        }
        .onChange(of: blocked) { _, busy in if busy { monitor.pauseForDiagnostics() } }
        .onChange(of: adapterState) { _, state in
            if !state.isReadyForScan { monitor.pause() }
        }
        .onChange(of: phase, initial: true) { _, phase in
            monitor.scenePhase = phase
            if phase != .active {
                monitor.saveCheckpoint()
            } else {
                monitor.checkDeadline()
                vehicleIntegration.sessionManager.wakeMonitor()
            }
        }
        .onChange(of: TripAlerts.shared.destination, initial: true) { _, id in
            guard let id else { return }
            showsSettings = false
            monitoringPage = nil
            showsEditVehicle = false
            path = [.trips, .trip(id)]
            TripAlerts.shared.destination = nil
        }
        .sheet(isPresented: $showsEditVehicle) {
            if let vehicle = store.vehicle {
                EditVehicleSheet(
                    initialDraft: vehicle.draft,
                    engineModel: vehicle.engineModel,
                    store: store,
                    onUnregister: unregisterVehicle
                )
            }
        }
        .fullScreenCover(item: $monitoringPage) { page in
            if let vehicle = store.vehicle {
                MonitoringView(page: page, vehicle: vehicle, monitor: monitor,
                               manager: vehicleIntegration.sessionManager, simulated: simulated, connect: checkAdapterConnection)
            }
        }
        .sheet(isPresented: $showsSettings) {
            AppearanceSettings(monitor: monitor, manager: vehicleIntegration.sessionManager,
                               vehicleID: store.vehicle?.id, connect: checkAdapterConnection)
        }
        .task(id: store.vehicle?.id) {
            await seedGarageStatusFixtureIfRequested()
        }
        .task {
            await openDebugDiagnosticDestinationIfRequested()
        }
    }

    @ViewBuilder
    private func destination(for route: VehicleAppRoute) -> some View {
        switch route {
        case .trips:
            TripHistory(vehicle: store.vehicle?.id ?? TripMonitor.personalID, simulated: simulated, monitor: monitor) {
                path.append(.trip($0))
            }
        case let .trip(key):
            if let row = try? context.fetch(FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == key })).first,
               (row.vehicleID == store.vehicle?.id || row.vehicleID == TripMonitor.personalID),
               row.simulated == simulated, row.finished, let trip = row.trip {
                TripReport(trip: trip, supportsModel: trip.hasOBD && (store.vehicle.map { NX300VehicleExploreView.supports($0.draft) } ?? false))
            } else {
                ContentUnavailableView("Trip unavailable", systemImage: "road.lanes")
            }
        case .troubleCodes:
            TroubleCodesView(reader: vehicleIntegration.troubleCodeReader)
        case .readiness:
            ReadinessView(reader: vehicleIntegration.readinessReader)
        case .freezeFrame:
            FreezeFrameView(reader: vehicleIntegration.freezeFrameReader)
        case .capabilities:
            if let vehicle = store.vehicle {
                CapabilityScanView(integration: vehicleIntegration,
                                   vehicle: capabilityDraft(vehicle),
                                   vin: vehicle.vin, vehicleID: vehicle.id, simulated: simulated,
                                   matchesDiagnosticProfile: capabilityProfileMatches(vehicle),
                                   scanning: $checkingCapabilities)
            }
        case .liveData:
            LiveDataView(reader: vehicleIntegration.liveDataReader)
        case .mode06:
            Mode06View(reader: vehicleIntegration.mode06Reader)
        }
    }

    private func capabilityDraft(_ vehicle: VehicleProfileEntity) -> VehicleDraft {
#if DEBUG
        if simulated && DebugLaunchConfiguration.mockScenario == .clusterOtherCar {
            return VehicleDraft(make: "Honda", model: "Civic", modelYear: "2020", fuelType: "Gasoline")
        }
#endif
        return vehicle.draft
    }

    private func capabilityProfileMatches(_ vehicle: VehicleProfileEntity) -> Bool {
        guard NX300VehicleExploreView.supports(vehicle.draft) else { return false }
        if simulated { return true }
        guard !vehicle.vin.isEmpty else { return false }
        if vehicle.diagnosticProfileID.isEmpty { return true }
        guard vehicle.diagnosticProfileID == "lexus-nx300-2020-na",
              let registry = try? DiagnosticProfileRegistry.bundled.get() else { return false }
        return registry.containsEnabledProfile(id: vehicle.diagnosticProfileID, version: vehicle.diagnosticProfileVersion)
    }

    private var adapterState: AdapterConnectionState {
        vehicleIntegration.sessionManager.connectionState
    }

    private func checkAdapterConnection() {
        guard adapterState != .searching else { return }
        Task {
            do {
                let manager = vehicleIntegration.sessionManager
                try await manager.prepareConnection()
                if !automatic, let vehicle = store.vehicle {
                    let generation = manager.connectionGeneration
                    let identity = try await vehicleIntegration.identityReader.readVehicleIdentity()
                    if generation == manager.connectionGeneration, store.vehicle?.id == vehicle.id,
                       store.vehicle?.vin == vehicle.vin,
                       TripMonitor.identityProblem(identity.vin, expected: vehicle.vin.uppercased()) == nil {
                        manager.rememberVerifiedAdapter(for: vehicle.id)
                        verifiedGarageConnection = GarageConnection(generation: generation, vehicleID: vehicle.id, vin: vehicle.vin)
                    }
                }
            } catch is CancellationError {
                // A diagnostic tool can take ownership of discovery without showing a stale failure.
            } catch {
                // The observable adapter state already presents the actionable failure.
            }
        }
    }

    private func openDiagnosticTool(_ route: VehicleAppRoute) {
        guard adapterState.isReadyForScan else { return }
        Task {
            await configureDiagnosticProfile(for: route)
            guard adapterState.isReadyForScan, path.isEmpty else { return }
            path.append(route)
        }
    }

    private func seedGarageStatusFixtureIfRequested() async {
#if DEBUG
        guard simulated, let vehicle = store.vehicle,
              ProcessInfo.processInfo.arguments.contains("-garageStatusFixture") else { return }
        let args = ProcessInfo.processInfo.arguments
        let date = Date.now
        let age: TimeInterval = args.contains("-garageOlderFixture") ? 86400 * 3 : 60
        let tank = args.contains("-garageZeroFixture") ? "00" : args.contains("-garageFullFixture") ? "FF" : "9E"
        let readings: [CapabilityScan.Reply] = [
            .init(pid: 0x2F, command: "012F", outcome: .received, payloads: [tank],
                  receivedAt: date.addingTimeInterval(-age)),
            .init(pid: 0xA6, command: "01A6", outcome: .received, payloads: ["000C9360"],
                  receivedAt: date.addingTimeInterval(-age - 20))
        ]
        let selected = readings.filter { reply in
            if args.contains("-garageTankOnlyFixture") { return reply.pid == 0x2F }
            if args.contains("-garageOdometerOnlyFixture") { return reply.pid == 0xA6 }
            return true
        }
        try? GarageReadings.save(selected, vehicle: vehicle.id, simulated: true, context: context)
#endif
    }

    private func openDebugDiagnosticDestinationIfRequested() async {
#if DEBUG
        guard path.isEmpty,
              DebugLaunchConfiguration.usesMockAdapter,
              let route = DebugLaunchConfiguration.diagnosticRoute else { return }
        do {
            try await vehicleIntegration.sessionManager.prepareConnection()
            await configureDiagnosticProfile(for: route)
            path.append(route)
        } catch {
            // The destination remains closed so Vehicle Home can present connection recovery.
        }
#endif
    }

    private func configureDiagnosticProfile(for route: VehicleAppRoute) async {
        guard route == .liveData || route == .mode06 else { return }
        guard let vehicle = store.vehicle,
              let vin = vehicle.vin.nilIfEmpty,
              let id = vehicle.diagnosticProfileID.nilIfEmpty,
              let version = vehicle.diagnosticProfileVersion.nilIfEmpty,
              let registry = try? DiagnosticProfileRegistry.bundled.get(),
              registry.containsEnabledProfile(id: id, version: version),
              let connectedIdentity = try? await vehicleIntegration.identityReader.readVehicleIdentity(),
              connectedIdentity.vin?.uppercased() == vin.uppercased() else {
            await vehicleIntegration.configureDiagnosticProfile(id: nil, version: nil)
            return
        }
        await vehicleIntegration.configureDiagnosticProfile(id: id, version: version)
    }

    private func unregisterVehicle() throws {
        guard let vehicleID = store.vehicle?.id else {
            throw VehicleProfileStore.StoreError.profileNotFound
        }
        monitor.pause()
        try context.delete(model: TripRecord.self, where: #Predicate { $0.vehicleID == vehicleID })
        try context.delete(model: GarageReadings.self, where: #Predicate { $0.vehicleID == vehicleID })
        try historyStore.clear(vehicleID: vehicleID)
        try store.unregister()
        for demo in [false, true] {
            UserDefaults.standard.removeObject(forKey: FuelCard.key(vehicleID, demo))
        }
        monitor.forget()
        if simulated { vehicleIntegration.sessionManager.disconnect() }
        else { vehicleIntegration.sessionManager.forgetAdapter() }
        path.removeAll()
        showsEditVehicle = false
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

private struct EditVehicleSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var store: VehicleProfileStore
    @State private var draft: VehicleDraft
    private let engineModel: String
    private let onUnregister: () throws -> Void
    @State private var persistenceError: String?

    private let selectionPolicy = VehicleRegistrationSelectionPolicy()

    init(
        initialDraft: VehicleDraft,
        engineModel: String,
        store: VehicleProfileStore,
        onUnregister: @escaping () throws -> Void
    ) {
        self.store = store
        self.engineModel = engineModel
        self.onUnregister = onUnregister
        _draft = State(initialValue: initialDraft)
    }

    var body: some View {
        NavigationStack {
            EditVehicleView(
                draft: $draft,
                engineModel: engineModel,
                canSubmit: canSave,
                onSave: save,
                onUnregister: unregister,
                onCancel: { dismiss() }
            )
        }
        .alert(
            "Could not save changes",
            isPresented: Binding(
                get: { persistenceError != nil },
                set: { if !$0 { persistenceError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceError ?? "An unknown persistence error occurred.")
        }
    }

    private var canSave: Bool {
        let mileage = draft.mileage.trimmingCharacters(in: .whitespacesAndNewlines)
        let mileageIsValid = mileage.isEmpty
            || Double(mileage).map { $0.isFinite && $0 >= 0 } == true
        return mileageIsValid
            && selectionPolicy.validates(VehicleRegistrationDraft(profile: draft))
    }

    private func save() {
        guard canSave else { return }

        do {
            try store.updatePresentation(
                trim: draft.trim,
                colour: draft.colour,
                mileage: draft.mileage
            )
            dismiss()
        } catch {
            persistenceError = error.localizedDescription
        }
    }

    private func unregister() {
        do {
            try onUnregister()
            dismiss()
        } catch {
            persistenceError = error.localizedDescription
        }
    }
}

private enum DebugLaunchConfiguration {
#if DEBUG
    private static let arguments = ProcessInfo.processInfo.arguments

    static var usesMockAdapter: Bool {
        arguments.contains("-useMockAdapter")
    }

    static var mockScenario: MockScanScenario {
        guard let index = arguments.firstIndex(of: "-mockScanScenario"),
              arguments.indices.contains(index + 1),
              let scenario = MockScanScenario(rawValue: arguments[index + 1]) else { return .serviceSoon }
        return scenario
    }

    static var diagnosticRoute: VehicleAppRoute? {
        if arguments.contains("-openMockTroubleCodes") { return .troubleCodes }
        if arguments.contains("-openMockReadiness") { return .readiness }
        if arguments.contains("-openMockFreezeFrame") { return .freezeFrame }
        if arguments.contains("-openMockLiveData") { return .liveData }
        if arguments.contains("-openMockMode06") { return .mode06 }
        return nil
    }
#else
    static let usesMockAdapter = false
    static let mockScenario = MockScanScenario.serviceSoon
    static let diagnosticRoute: VehicleAppRoute? = nil
#endif
}

private struct AppearanceSettings: View {
    let monitor: TripMonitor
    let manager: AdapterSessionManager
    let vehicleID: UUID?
    let connect: () -> Void
    @AppStorage(AppTheme.key) private var theme = AppTheme.dark
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Theme").font(.headline)
                HStack(spacing: 12) {
                    ForEach(AppTheme.allCases, id: \.self) { choice in
                        Button { theme = choice } label: {
                            VStack(spacing: 12) {
                                Image(systemName: choice == .dark ? "moon.fill" : "sun.max.fill")
                                    .font(.title)
                                Text(choice.rawValue.capitalized).font(.headline)
                            }
                            .frame(maxWidth: .infinity, minHeight: 112)
                            .foregroundStyle(choice == .dark ? Color.white : .black)
                            .background(choice == .dark ? Color(white: 0.1) : .white,
                                        in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18)
                                .stroke(theme == choice ? CarPalColor.accent : CarPalColor.hairline, lineWidth: 2))
                            .overlay(alignment: .topTrailing) {
                                if theme == choice {
                                    Image(systemName: "checkmark.circle.fill").padding(10)
                                        .foregroundStyle(choice == .dark ? Color.cyan : .blue)
                                        .accessibilityHidden(true)
                                }
                            }
                        }.buttonStyle(.plain).accessibilityLabel(choice.rawValue.capitalized)
                            .accessibilityAddTraits(theme == choice ? .isSelected : [])
                    }
                }
                Divider()
                Label("Drive monitoring", systemImage: "road.lanes").font(.headline)
                MonitoringControls(monitor: monitor, manager: manager, vehicleID: vehicleID,
                                   simulated: DebugLaunchConfiguration.usesMockAdapter, connect: connect)
                Spacer()
            }.padding(20)
            }.background(CarPalCanvas())
                .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }.preferredColorScheme(theme.scheme).presentationDetents([.large])
    }
}

private enum VehicleAppRoute: Hashable {
    case trips
    case trip(UUID)
    case troubleCodes
    case readiness
    case freezeFrame
    case capabilities
    case liveData
    case mode06
}
