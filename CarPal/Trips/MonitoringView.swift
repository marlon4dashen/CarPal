import CoreMotion
import SwiftUI
import UserNotifications

enum MonitoringPage: String, Identifiable {
    case setup, status
    var id: String { rawValue }
}

enum MonitoringReadiness: String {
    case off = "Monitoring off"
    case waiting = "On standby"
    case setup = "Finish setup"
    case bluetooth = "Bluetooth off"
    case blocked = "Check Bluetooth"
    case phone = "Phone only"
    case recording = "Recording"
    case demo = "Demo mode"
    case limited = "Check access"

    var symbol: String {
        switch self {
        case .off: "pause.circle"
        case .waiting: "antenna.radiowaves.left.and.right"
        case .setup, .blocked, .bluetooth, .limited: "exclamationmark.circle"
        case .phone: "iphone"
        case .recording: "waveform.path.ecg"
        case .demo: "play.circle"
        }
    }

    var color: Color {
        switch self {
        case .setup, .blocked, .bluetooth, .limited: CarPalColor.warning
        case .recording: CarPalColor.petrol
        case .off: CarPalColor.secondaryInk
        default: CarPalColor.accent
        }
    }

    static func resolve(automatic: Bool, simulated: Bool, saved: Bool,
                        radioOff: Bool = false, blocked: Bool = false, limited: Bool = false, obd: Bool, phone: Bool) -> Self {
        if simulated { return .demo }
        if !automatic { return .off }
        if obd && !blocked && !radioOff { return .recording }
        if phone { return .phone }
        if radioOff { return .bluetooth }
        if blocked { return .blocked }
        if limited { return .limited }
        return saved ? .waiting : .setup
    }
}

extension TripMonitor {
    func readiness(manager: AdapterSessionManager, vehicle: UUID, automatic: Bool,
                   simulated: Bool, phoneEnabled: Bool) -> MonitoringReadiness {
        .resolve(automatic: automatic, simulated: simulated, saved: manager.hasBinding(for: vehicle),
                 radioOff: manager.radioPoweredOff, blocked: manager.bluetoothIssue != nil,
                 limited: phoneEnabled && (!backgroundLocation || !preciseLocation ||
                    CMMotionActivityManager.authorizationStatus() != .authorized), obd: recordingOBD, phone: recordingPhone)
    }
}

struct MonitoringView: View {
    let page: MonitoringPage
    let vehicle: VehicleProfileEntity
    let monitor: TripMonitor
    let manager: AdapterSessionManager
    let simulated: Bool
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
                        Text(state.rawValue).font(.carPalTitle)
                        if !simulated && automatic { Text(monitor.status).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Label([vehicle.modelYear, vehicle.make, vehicle.variant.isEmpty ? vehicle.model : vehicle.variant]
                        .joined(separator: " ") + (simulated ? " · Demo" : ""), systemImage: "car.fill")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    MonitoringControls(monitor: monitor, manager: manager, vehicleID: vehicle.id, simulated: simulated)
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
                    if !simulated {
                        if manager.bluetoothIssue != nil {
                            Text("Enable Bluetooth and allow CarPal access to resume vehicle readings.").font(.footnote)
                            settingsLink
                        } else if !saved {
                            Text("Connect your adapter in the garage while parked with the car on.").font(.footnote)
                        } else {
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
