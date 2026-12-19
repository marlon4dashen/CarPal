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
    private var simulated: Bool { DebugLaunchConfiguration.usesMockAdapter }
    private var blocked: Bool {
        path.contains { [.liveData, .troubleCodes, .mode06, .freezeFrame, .readiness].contains($0) }
    }

    @State private var path: [VehicleAppRoute] = []
    @State private var showsSettings = false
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
                        tireDemo: tireDemo,
                        vehicleID: vehicle.id,
                        simulated: simulated,
                        tripStatus: automatic ? monitor.status : "Automatic trips off",
                        onReport: { path.append(.trip($0)) },
                        onCheckAdapter: checkAdapterConnection,
                        onEdit: { showsEditVehicle = true },
                        onTrips: { path.append(.trips) },
                        onTroubleCodes: { openDiagnosticTool(.troubleCodes) },
                        onReadiness: { openDiagnosticTool(.readiness) },
                        onFreezeFrame: { openDiagnosticTool(.freezeFrame) },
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
        .task(id: monitor.lastReading) {
            guard let last = monitor.lastReading else { return }
            while !Task.isCancelled && monitor.lastReading == last {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                monitor.checkDeadline()
            }
        }
        .onChange(of: store.vehicle?.id) { previous, current in
            // Only a new physical registration opens setup. Launch and reconnection do not.
            if previous == nil, current != nil, !simulated, !automatic { showsSettings = true }
        }
        .onChange(of: blocked) { _, busy in if busy { monitor.pauseForDiagnostics() } }
        .onChange(of: adapterState) { _, state in
            if !state.isReadyForScan { monitor.pause() }
        }
        .onChange(of: phase, initial: true) { _, phase in
            monitor.foreground = phase == .active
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
        .sheet(isPresented: $showsSettings) {
            AppearanceSettings(monitor: monitor, manager: vehicleIntegration.sessionManager,
                               vehicleID: store.vehicle?.id)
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
        case .liveData:
            LiveDataView(reader: vehicleIntegration.liveDataReader)
        case .mode06:
            Mode06View(reader: vehicleIntegration.mode06Reader)
        }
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
                       TripMonitor.identityProblem(identity.vin, expected: vehicle.vin.uppercased()) == nil {
                        manager.rememberVerifiedAdapter(for: vehicle.id)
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
        try historyStore.clear(vehicleID: vehicleID)
        try store.unregister()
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
    @AppStorage("phoneTrips") private var phoneTrips = false
    @AppStorage("tripRoutes") private var routes = false
    @AppStorage("automaticTrips") private var automatic = false
    @AppStorage("tripAlerts") private var alerts = false
    @State private var denied = false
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
                Toggle("Automatic trips", isOn: $automatic)
                Text("CarPal reconnects to your saved adapter and checks the VIN before recording. Background readings depend on iOS.")
                    .font(.caption).foregroundStyle(.secondary)
                if let vehicleID, !DebugLaunchConfiguration.usesMockAdapter {
                    if let issue = manager.bluetoothIssue {
                        Label(issue + " · Vehicle readings paused", systemImage: "antenna.radiowaves.left.and.right.slash")
                            .font(.subheadline).foregroundStyle(CarPalColor.warning)
                    }
                    if manager.hasBinding(for: vehicleID) {
                        HStack {
                            Label("Adapter saved", systemImage: "checkmark.circle")
                            Spacer()
                            Button("Change adapter") { manager.forgetAdapter() }
                        }.font(.subheadline)
                        Text("To change adapters, unplug the old one first. Your vehicle stays registered.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("With the car on, connect the adapter once in the garage to save it. Your registration stays in place.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Toggle("Detect trips with iPhone", isOn: $phoneTrips)
                    .disabled(!automatic || DebugLaunchConfiguration.usesMockAdapter)
                    .onChange(of: phoneTrips) { _, enabled in monitor.configurePhone(enabled && automatic) }
                if automatic {
                    Text("With iPhone detection, trips can start or continue without Bluetooth. Vehicle readings resume after reconnection.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if phoneTrips {
                    Text("Uses Motion & Fitness and background location to detect vehicle travel, including passenger rides. Coordinates stay off disk unless route recording is on. Background tracking uses battery.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Request Always location access") { monitor.requestBackground() }
                        .disabled(!automatic)
                }
                Toggle("Record trip routes", isOn: $routes)
                    .disabled(!automatic)
                    .onChange(of: routes) { _, enabled in monitor.configureRoutes(enabled) }
                if routes || phoneTrips {
                    Text(monitor.locationSummary).font(.caption)
                }
                if routes && !phoneTrips {
                    Text("Enable iPhone detection to start tracking before the adapter connects.").font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Trip report notifications", isOn: $alerts)
                    .disabled(!automatic)
                    .onChange(of: alerts) { _, enabled in
                        guard enabled else { return }
                        Task {
                            denied = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) != true
                            if denied { alerts = false }
                        }
                    }
                if denied { Text("Allow notifications in iOS Settings.").font(.caption) }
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
    case liveData
    case mode06
}
