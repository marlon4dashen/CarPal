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
            if let vehicle = store.vehicle {
                try historyStore.load(vehicleID: vehicle.id)
            }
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

    @State private var path: [VehicleAppRoute] = []
    @State private var presentedDestination: PlaceholderDestination?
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
                        assessment: latestAssessment,
                        scanUnavailabilityReason: vehicle.scanUnavailabilityReason,
                        onCheckAdapter: checkAdapterConnection,
                        onScan: startScan,
                        onEdit: { showsEditVehicle = true },
                        onHistory: { path.append(.history) },
                        onTroubleCodes: { openDiagnosticTool(.troubleCodes) },
                        onReadiness: { openDiagnosticTool(.readiness) },
                        onFreezeFrame: { openDiagnosticTool(.freezeFrame) },
                        onLiveData: { openDiagnosticTool(.liveData) },
                        onMode06: { openDiagnosticTool(.mode06) },
                        onSettings: { presentedDestination = .settings }
                    )
                } else {
                    VehicleRegistrationView(
                        store: store,
                        integration: vehicleIntegration,
                        identificationClient: identificationClient
                    )
                }
            }
            .navigationDestination(for: VehicleAppRoute.self) { route in
                destination(for: route)
            }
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
        .alert(item: $presentedDestination) { destination in
            Alert(
                title: Text(destination.title),
                message: Text(destination.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .task {
            await openDebugDiagnosticDestinationIfRequested()
        }
    }

    @ViewBuilder
    private func destination(for route: VehicleAppRoute) -> some View {
        switch route {
        case .scan:
            if let vehicle = store.vehicle {
                ScanProcessView(coordinator: QuickScanCoordinator(
                    sessionManager: vehicleIntegration.sessionManager,
                    reader: vehicleIntegration.quickScanReader,
                    vehicleID: vehicle.id,
                    context: QuickScanVehicleContext(
                        savedVIN: vehicle.vin.nilIfEmpty,
                        profileID: vehicle.diagnosticProfileID.nilIfEmpty,
                        profileVersion: vehicle.diagnosticProfileVersion.nilIfEmpty
                    )
                )) { result in
                    try historyStore.save(result)
                    path = [.result(result.id)]
                }
            } else {
                ContentUnavailableView("Vehicle unavailable", systemImage: "car.fill")
            }
        case let .result(id):
            if let result = historyStore.result(id: id) {
                ScanResultView(
                    result: result,
                    onPrimaryAction: { handlePrimaryAction(for: result) },
                    onHome: { path.removeAll() }
                )
            } else {
                ContentUnavailableView(
                    "Scan result unavailable",
                    systemImage: "exclamationmark.triangle"
                )
            }
        case .history:
            ScanHistoryView(results: historyStore.results) { id in
                path.append(.result(id))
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
                try await vehicleIntegration.sessionManager.prepareConnection()
            } catch is CancellationError {
                // A scan can take ownership of discovery without showing a stale failure.
            } catch {
                // The observable adapter state already presents the actionable failure.
            }
        }
    }

    private func startScan() {
        guard path.isEmpty, adapterState.isReadyForScan,
              let vehicle = store.vehicle, vehicle.scanUnavailabilityReason == nil else { return }
        path.append(.scan)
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

    private var latestAssessment: AssessmentPreview? {
        if let latest = historyStore.results.first {
            return AssessmentPreview(
                status: latest.status,
                scannedAt: latest.scannedAt,
                nextAction: latest.action.title,
                quickStatus: latest.quickAssessment == nil ? nil : latest.displayStatus,
                confidence: latest.quickAssessment?.confidence.rawValue
            )
        }
        return DebugLaunchConfiguration.assessment
    }

    private func handlePrimaryAction(for result: ScanResult) {
        if result.action == .scanAgain {
            path.removeAll()
            startScan()
        } else {
            path.removeAll()
        }
    }

    private func unregisterVehicle() throws {
        guard let vehicleID = store.vehicle?.id else {
            throw VehicleProfileStore.StoreError.profileNotFound
        }
        try historyStore.clear(vehicleID: vehicleID)
        try store.unregister()
        vehicleIntegration.sessionManager.disconnect()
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

    static var assessment: AssessmentPreview? {
        nil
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
    static let assessment: AssessmentPreview? = nil
    static let diagnosticRoute: VehicleAppRoute? = nil
#endif
}

private enum PlaceholderDestination: String, Identifiable {
    case settings

    var id: Self { self }

    var title: String {
        switch self {
        case .settings:
            "Settings"
        }
    }

    var message: String {
        switch self {
        case .settings:
            "App and developer settings arrive in a later milestone."
        }
    }
}

private enum VehicleAppRoute: Hashable {
    case scan
    case result(UUID)
    case history
    case troubleCodes
    case readiness
    case freezeFrame
    case liveData
    case mode06
}
