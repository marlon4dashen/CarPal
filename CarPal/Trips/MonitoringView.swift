import CoreMotion
import SwiftUI
import UserNotifications

enum MonitoringPage: String, Identifiable {
    case setup, status
    var id: String { rawValue }
}

enum MonitoringReadiness: String {
    case off = "Monitoring off"
    case setup = "Setup required"
    case phone = "Phone monitoring ready"
    case adapter = "OBD monitoring ready"
    case limited = "Limited phone access"
    case full = "Full monitoring ready"
    case demo = "Demo mode"

    var stage: MonitoringStage? {
        switch self {
        case .off, .demo: nil
        case .setup: .setup
        case .phone, .adapter, .limited: .partial
        case .full: .full
        }
    }

    var symbol: String {
        switch self {
        case .off: "pause.circle"
        case .setup: "exclamationmark.circle"
        case .phone, .limited: "iphone"
        case .adapter: "cable.connector"
        case .full: "checkmark.circle"
        case .demo: "play.circle"
        }
    }

    var color: Color { stage?.color ?? CarPalColor.secondaryInk }

    static func resolve(automatic: Bool, simulated: Bool, adapter: Bool,
                        phone: Bool, limitedPhone: Bool = false) -> Self {
        if simulated { return .demo }
        if !automatic { return .off }
        if phone && adapter { return .full }
        if phone { return .phone }
        if adapter { return .adapter }
        return limitedPhone ? .limited : .setup
    }
}

enum MonitoringStage: String, CaseIterable, Identifiable {
    case setup = "Setup"
    case partial = "Partial"
    case full = "Full"
    var id: Self { self }
    var color: Color {
        switch self {
        case .setup: CarPalColor.danger
        case .partial: CarPalColor.warning
        case .full: CarPalColor.ready
        }
    }

    func explanation(for state: MonitoringReadiness) -> (String, String) {
        switch self {
        case .setup:
            return ("Setup required", "Neither source is ready. Enable iPhone detection or connect your adapter while parked.")
        case .partial where state == .phone:
            return (state.rawValue, "Your iPhone can track trips without vehicle diagnostics. OBD readings can join once your adapter reconnects and the VIN matches.")
        case .partial where state == .adapter:
            return (state.rawValue, "Your adapter can record vehicle readings. Enable iPhone detection and grant background access to keep tracking when Bluetooth drops.")
        case .partial where state == .limited:
            return (state.rawValue, "Your iPhone may miss background trips. Check Motion & Fitness, Always location access and Precise Location.")
        case .partial:
            return ("Partial monitoring", "One source can track your drive. Phone-only trips lack vehicle readings. Adapter-only trips can have gaps if Bluetooth drops.")
        case .full:
            return ("Full monitoring ready", "Your iPhone can track trips and your saved adapter can add vehicle readings after VIN verification. iOS may still limit background recording.")
        }
    }
}

extension TripMonitor {
    func readiness(manager: AdapterSessionManager, vehicle: UUID, automatic: Bool,
                   simulated: Bool, phoneEnabled: Bool) -> MonitoringReadiness {
        #if DEBUG
        if simulated, let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-mockReadiness"),
           let value = ProcessInfo.processInfo.arguments.dropFirst(index + 1).first,
           let preview = ["setup": MonitoringReadiness.setup, "phone": .phone, "full": .full][value] {
            return preview
        }
        #endif
        let phone = phoneEnabled && backgroundLocation && preciseLocation &&
            CMMotionActivityManager.authorizationStatus() == .authorized
        let adapter = manager.radioPoweredOn && manager.hasBinding(for: vehicle)
        let active = recordingPhone || recordingOBD
        return .resolve(automatic: automatic, simulated: simulated,
                        adapter: adapter && (!active || recordingOBD),
                        phone: phone && (!active || recordingPhone),
                        limitedPhone: phoneEnabled && (canUpgradeLocation || backgroundLocation))
    }
}

struct MonitoringView: View {
    let page: MonitoringPage
    let vehicle: VehicleProfileEntity
    let monitor: TripMonitor
    let manager: AdapterSessionManager
    let simulated: Bool
    let connect: () -> Void
    @AppStorage("automaticTrips") private var automatic = false
    @AppStorage("phoneTrips") private var phoneEnabled = false
    @AppStorage(AppTheme.key) private var theme = AppTheme.dark
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let setup = page == .setup
        let state = monitor.readiness(manager: manager, vehicle: vehicle.id, automatic: automatic, simulated: simulated, phoneEnabled: phoneEnabled)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if setup {
                        VehicleImageRenderer(asset: VehicleVisualCatalog.asset(for: vehicle.draft),
                            paintColor: LexusVehicleCatalogRepository.shared.renderColor(for: vehicle.draft.colour))
                            .frame(height: 138)
                            .background(EllipticalGradient(colors: [CarPalColor.studio.opacity(0.45), .clear],
                                                           center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                        Label("Vehicle registered", systemImage: "checkmark.circle.fill")
                            .font(.carPalEyebrow).foregroundStyle(CarPalColor.petrol)
                        Text("Set up your drives").font(.carPalTitle)
                    } else {
                        Image(systemName: state.symbol).font(.system(size: 38, weight: .medium))
                            .foregroundStyle(state.color).frame(width: 86, height: 86)
                            .background(state.color.opacity(0.12), in: Circle())
                            .overlay(Circle().stroke(state.color.opacity(0.35)))
                        Text(state.rawValue).font(.carPalTitle).foregroundStyle(state.color).multilineTextAlignment(.center)
                        if !simulated && automatic { Text(monitor.status).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Label([vehicle.modelYear, vehicle.make, vehicle.variant.isEmpty ? vehicle.model : vehicle.variant]
                        .joined(separator: " ") + (simulated ? " · Demo" : ""), systemImage: "car.fill")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    MonitoringControls(monitor: monitor, manager: manager, vehicleID: vehicle.id, simulated: simulated, connect: connect)
                }.frame(maxWidth: 560).padding(20)
            }
            .background(CarPalCanvas())
            .navigationTitle(setup ? "Drive setup" : "Monitoring status")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !setup { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                if setup {
                    Button("Enter Garage") { dismiss() }
                        .buttonStyle(CarPalPrimaryButtonStyle()).accessibilityIdentifier("monitor.enter")
                        .padding(.horizontal, 20).padding(.vertical, 10).background(.regularMaterial)
                }
            }
        }.preferredColorScheme(theme.scheme)
    }
}

struct MonitoringControls: View {
    let monitor: TripMonitor
    let manager: AdapterSessionManager
    let vehicleID: UUID?
    let simulated: Bool
    let connect: () -> Void
    @AppStorage("automaticTrips") private var automatic = false
    @AppStorage("phoneTrips") private var phone = false
    @AppStorage("tripRoutes") private var routes = false
    @AppStorage("tripAlerts") private var alerts = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var motion = CMMotionActivityManager.authorizationStatus()
    @State private var notifications: UNAuthorizationStatus = .notDetermined
    @State private var confirmChange = false

    private var motionLabel: String {
        guard CMMotionActivityManager.isActivityAvailable() else { return "Unavailable" }
        switch motion {
        case .authorized: return "Allowed"
        case .notDetermined: return "Not requested"
        default: return "Unavailable"
        }
    }

    private func fact(_ name: String, _ icon: String, _ value: String, good: Bool) -> some View {
        HStack {
            Label(name, systemImage: icon)
            Spacer()
            Text(value).font(.subheadline.weight(.medium))
                .foregroundStyle(good ? CarPalColor.petrol : CarPalColor.secondaryInk)
        }.accessibilityElement(children: .combine)
    }

    private var settingsLink: some View {
        Button("Open iOS Settings") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }.font(.subheadline.bold())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $automatic) { Label("Automatic trips", systemImage: "road.lanes") }
                    .font(.headline)
                Text(simulated ? "Demo mode uses simulated readings. Background monitoring is disabled." :
                     "CarPal reconnects and checks your vehicle before recording. iOS may limit background readings.")
                    .font(.footnote).foregroundStyle(.secondary)
                if let vehicleID {
                    Divider()
                    let saved = manager.hasBinding(for: vehicleID)
                    fact("OBD adapter", "cable.connector", simulated ? "Simulated" : saved ? "Saved" : "Not saved", good: saved)
                    let radio = manager.bluetoothIssue ?? (manager.connectionState.isReadyForScan ? "Connected" :
                        (manager.radioPoweredOn ? "On" : "Not checked"))
                    fact("Bluetooth", "antenna.radiowaves.left.and.right", simulated ? "Simulated" : radio,
                         good: !simulated && manager.bluetoothIssue == nil && manager.radioPoweredOn)
                    let adapter = AdapterStatusPresentation(state: manager.connectionState)
                    if manager.bluetoothIssue == nil {
                        if adapter.actionTitle != nil {
                            Button(action: connect) {
                                HStack {
                                    Image(systemName: "cable.connector").font(.title2)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(simulated ? "Connect demo adapter" : "Connect OBD-II adapter").font(.headline)
                                        Text(manager.connectionState == .notChecked ? "Park with the ignition on" : adapter.detail)
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.right.circle.fill").font(.title2)
                                }
                                .padding(14).foregroundStyle(CarPalColor.accent)
                                .background(CarPalColor.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                            }.buttonStyle(.plain).accessibilityIdentifier("adapter.connect")
                        } else {
                            Label(adapter.title, systemImage: adapter.systemImage).font(.subheadline)
                        }
                    }
                    if !simulated {
                        if manager.bluetoothIssue != nil {
                            Text("Enable Bluetooth and allow CarPal access to resume vehicle readings.").font(.footnote)
                            settingsLink
                        } else if saved {
                            Button("Change adapter") { confirmChange = true }.font(.footnote.bold())
                                .confirmationDialog("Unplug the old adapter first. Your registration will stay saved.",
                                                    isPresented: $confirmChange, titleVisibility: .visible) {
                                    Button("Change adapter") { manager.forgetAdapter() }
                                }
                        }
                    }
                }
            }.monitorPanel()
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $phone) { Label("Detect trips with iPhone", systemImage: "iphone") }
                    .disabled(!automatic || simulated)
                    .onChange(of: phone) { _, enabled in monitor.configurePhone(enabled && automatic) }
                Text("Keep recording without Bluetooth. Uses motion and background location, including on passenger rides. May increase battery use.")
                    .font(.footnote).foregroundStyle(.secondary)
                Group {
                    fact("Motion & Fitness", "figure.walk", motionLabel, good: motion == .authorized)
                    fact("Location", "location", monitor.monitoringLocation, good: monitor.backgroundLocation)
                    if !simulated && automatic && (phone || routes) {
                        if phone && monitor.canUpgradeLocation {
                            Button("Request Always access") { monitor.requestBackground() }.font(.subheadline.bold())
                        }
                        if !monitor.preciseLocation { Text("Enable Precise Location for better route coverage.").font(.footnote) }
                        if !monitor.backgroundLocation || !monitor.preciseLocation || (phone && motion != .authorized) {
                            settingsLink
                        }
                    }
                }
                Divider()
                Toggle(isOn: $routes) { Label("Record trip routes", systemImage: "map") }
                    .disabled(!automatic || simulated)
                    .onChange(of: routes) { _, enabled in monitor.configureRoutes(enabled) }
                Text("Route coordinates stay on this iPhone and are saved only when enabled.")
                    .font(.footnote).foregroundStyle(.secondary)
                Divider()
                Toggle(isOn: $alerts) { Label("Trip report notifications", systemImage: "bell") }
                    .disabled(!automatic || simulated)
                    .onChange(of: alerts) { _, enabled in
                        guard enabled else { return }
                        Task {
                            let center = UNUserNotificationCenter.current()
                            _ = try? await center.requestAuthorization(options: [.alert])
                            notifications = await center.notificationSettings().authorizationStatus
                            if notifications != .authorized { alerts = false }
                        }
                    }
                if notifications == .denied && !simulated {
                    Text("Notifications are disabled in iOS.").font(.footnote)
                    settingsLink
                }
            }.monitorPanel()
        }
        .tint(CarPalColor.accent)
        .task(id: phase) {
            guard phase == .active, !simulated else { return }
            motion = CMMotionActivityManager.authorizationStatus()
            notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
    }
}

private extension View {
    func monitorPanel() -> some View {
        padding(16).background(CarPalColor.surface, in: RoundedRectangle(cornerRadius: CarPalRadius.card))
            .overlay(RoundedRectangle(cornerRadius: CarPalRadius.card).stroke(CarPalColor.hairline))
    }
}
