import SwiftData
import SwiftUI

struct VehicleHomeView: View {
    let vehicle: VehicleDraft
    let adapterState: AdapterConnectionState
    let bluetoothIssue: String?
    let readiness: MonitoringReadiness
    let onMonitoring: () -> Void
    let tireDemo: Bool
    let vehicleID: UUID
    let simulated: Bool
    let tripStatus: String
    let onReport: (UUID) -> Void
    let onCheckAdapter: () -> Void
    let onEdit: () -> Void
    var onTrips: () -> Void = {}
    let onTroubleCodes: () -> Void
    let onReadiness: () -> Void
    let onFreezeFrame: () -> Void
    let onLiveData: () -> Void
    let onMode06: () -> Void
    let onSettings: () -> Void

    @State private var toolsOpen = false
    @State private var pendingTool: (() -> Void)?
    private let ice = CarPalColor.accent
    private var adapter: AdapterStatusPresentation { .init(state: adapterState) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                identity.padding(.horizontal, 22)
                GarageTrips(vehicleID: vehicleID, simulated: simulated, vehicle: vehicle,
                            tireDemo: tireDemo, status: tripStatus, open: onReport, history: onTrips)
                if bluetoothIssue == nil, let title = adapter.actionTitle {
                    Button(action: onCheckAdapter) {
                        Label("Connect adapter", systemImage: "bolt.horizontal.circle")
                    }.buttonStyle(GarageActionStyle(color: ice)).accessibilityLabel(title)
                        .padding(.horizontal, 20)
                }
            }
            .frame(maxWidth: 570)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .background(CarPalColor.canvas.ignoresSafeArea())
        .navigationTitle("Garage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(CarPalColor.canvas, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { toolsOpen = true } label: {
                    Image(systemName: "wrench.adjustable.fill")
                }.accessibilityLabel("Advanced Tools")
                Button(action: onSettings) {
                    Image(systemName: "gearshape.fill")
                }.accessibilityLabel("Settings")
            }
        }
        .sheet(isPresented: $toolsOpen, onDismiss: {
            let action = pendingTool
            pendingTool = nil
            action?()
        }) {
            NavigationStack {
                ScrollView { diagnosticTools.padding() }
                    .background(CarPalColor.canvas)
                    .navigationTitle("Advanced Tools")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { toolsOpen = false } }
            }.tint(ice)
        }
    }

    private var identity: some View {
        ViewThatFits(in: .horizontal) {
            HStack { profile; Spacer(); connection }
            VStack(alignment: .leading) { profile; connection }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var profile: some View {
        Button(action: onEdit) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(vehicle.modelYear)  \(vehicle.make.uppercased())")
                    .font(.caption.bold()).tracking(2).foregroundStyle(ice)
                HStack {
                    Text(vehicle.variant.isEmpty ? vehicle.model : vehicle.variant)
                        .font(.largeTitle.weight(.semibold))
                    Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
                }
                Text([vehicle.trim, vehicle.mileage.isEmpty ? "" : "\(vehicle.mileage) km"]
                    .filter { !$0.isEmpty }.joined(separator: "  ·  "))
                    .font(.subheadline).foregroundStyle(CarPalColor.ink.opacity(0.72))
            }
        }.buttonStyle(.plain).accessibilityHint("Edit vehicle details")
    }

    private var connection: some View {
        Button(action: onMonitoring) {
            HStack(spacing: 6) {
                Image(systemName: readiness.symbol)
                Text(readiness == .demo ? "Monitoring" : readiness.rawValue).font(.caption.bold())
                Image(systemName: "chevron.right").font(.caption2.bold())
            }.padding(.horizontal, 12).padding(.vertical, 9)
                .foregroundStyle(readiness.color)
                .background(readiness.color.opacity(0.12), in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel("Monitoring status")
            .accessibilityValue(readiness.rawValue)
            .accessibilityIdentifier("monitor.open")
    }

    private var diagnosticTools: some View {
        VStack(spacing: CarPalSpacing.small) {
            if !adapterState.isReadyForScan {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Connect the adapter to use tools", systemImage: "bolt.horizontal.circle")
                        .font(.carPalBody.weight(.bold))
                    Text(bluetoothIssue ?? adapter.detail).foregroundStyle(CarPalColor.ink.opacity(0.76))
                    if bluetoothIssue != nil {
                        Text("Enable Bluetooth in Settings to resume vehicle readings.").font(.caption)
                    } else if let title = adapter.actionTitle {
                        Button(title, action: onCheckAdapter).buttonStyle(.bordered)
                    } else {
                        ProgressView(adapter.title)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            }

            diagnosticToolButton(
                title: "Trouble Codes",
                detail: "Start here to see which codes the vehicle reported",
                systemImage: "exclamationmark.bubble.fill",
                action: onTroubleCodes
            )
            diagnosticToolButton(
                title: "Emissions Readiness",
                detail: "Check the engine light and emissions monitors",
                systemImage: "checklist.checked",
                action: onReadiness
            )
            diagnosticToolButton(
                title: "Freeze Frame",
                detail: "View conditions captured when a fault was stored",
                systemImage: "camera.metering.matrix",
                action: onFreezeFrame
            )
            diagnosticToolButton(
                title: "Live Data",
                detail: "Choose a sensor to graph its readings",
                systemImage: "waveform.path.ecg",
                action: onLiveData
            )
            diagnosticToolButton(
                title: "ECU Self-Tests",
                detail: "Review supported Mode 06 test results",
                systemImage: "cpu.fill",
                action: onMode06
            )
        }
    }

    private func diagnosticToolButton(
        title: String,
        detail: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            pendingTool = action
            toolsOpen = false
        } label: {
            HStack(spacing: CarPalSpacing.medium) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(ice)
                    .frame(width: 42, height: 42)
                    .background(ice.opacity(0.1))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                    Text(title)
                        .font(.carPalBody.weight(.bold))
                        .foregroundStyle(CarPalColor.ink)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(CarPalColor.ink.opacity(0.76))
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: CarPalSpacing.small)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CarPalColor.ink.opacity(0.76))
            }
            .padding(16)
            .background(CarPalColor.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .disabled(!adapterState.isReadyForScan)
        .opacity(adapterState.isReadyForScan ? 1 : 0.56)
        .accessibilityHint(
            adapterState.isReadyForScan
                ? "Opens the standalone \(title) tool"
                : "Connect the adapter before opening this tool"
        )
    }

}

private struct GarageActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline)
            .foregroundStyle(CarPalColor.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

private struct GarageTrips: View {
    @Query private var records: [TripRecord]
    let vehicle: VehicleDraft
    let tireDemo: Bool
    let status: String
    let open: (UUID) -> Void
    let history: () -> Void

    init(vehicleID: UUID, simulated: Bool, vehicle: VehicleDraft, tireDemo: Bool,
         status: String, open: @escaping (UUID) -> Void, history: @escaping () -> Void) {
        self.vehicle = vehicle
        self.tireDemo = tireDemo
        self.status = status
        self.open = open
        self.history = history
        var query = FetchDescriptor<TripRecord>(predicate: #Predicate {
            $0.vehicleID == vehicleID && $0.simulated == simulated && $0.finished
        }, sortBy: [SortDescriptor(\TripRecord.start, order: .reverse)])
        query.fetchLimit = 1
        _records = Query(query)
    }

    var body: some View {
        let trip = records.first?.trip
        NX300VehicleExploreView(vehicle: vehicle, tireDemo: tireDemo, trip: trip)
        VStack(spacing: 12) {
            Button(action: history) {
                HStack {
                    Label("Trip History", systemImage: "road.lanes").font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.accessibilityIdentifier("trips.open")
            if let trip {
                let brief = trip.brief
                Divider()
                Button { open(trip.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text((trip.simulated ? "Simulation · " : "") + "Last drive · " + trip.start.formatted())
                                .font(.caption).foregroundStyle(.secondary)
                            Label(brief.title, systemImage: brief.attention ? "exclamationmark.triangle.fill" : "waveform.path.ecg")
                                .font(.headline).foregroundStyle(brief.attention ? CarPalColor.warning : CarPalColor.accent)
                            Text(trip.detail).font(.subheadline)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.contentShape(Rectangle())
                }.accessibilityIdentifier("trip.latest")
            }
            Text(status).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(.plain).padding(16)
            .background(CarPalColor.surface, in: RoundedRectangle(cornerRadius: 22))
            .padding(.horizontal, 20)
    }
}
