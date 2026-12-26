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
    let onCheckAdapter: () -> Void
    let onEdit: () -> Void
    var onTrips: () -> Void = {}
    let onTroubleCodes: () -> Void
    let onReadiness: () -> Void
    let onFreezeFrame: () -> Void
    let onCapabilities: () -> Void
    let onLiveData: () -> Void
    let onMode06: () -> Void
    let onSettings: () -> Void

    @State private var toolsOpen = false
    @State private var pendingTool: (() -> Void)?
    private let ice = CarPalColor.accent
    private var adapter: AdapterStatusPresentation { .init(state: adapterState) }

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(spacing: 0) {
                    identity.padding(.horizontal, 22)
                    GarageWeatherView(simulated: simulated).padding(.horizontal, 22).padding(.top, 8)
                    Spacer(minLength: 12)
                    GarageVehicle(vehicleID: vehicleID, simulated: simulated, vehicle: vehicle, tireDemo: tireDemo)
                    Spacer(minLength: 12)
                    GarageStatusView(vehicle: vehicleID, simulated: simulated, mileage: vehicle.mileage)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                    MonitoringProgress(state: readiness, simulated: simulated, open: onMonitoring, settings: onSettings)
                        .padding(.horizontal, 20)
                }
                .frame(maxWidth: 570, minHeight: max(0, viewport.size.height - 32))
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(CarPalColor.canvas.ignoresSafeArea())
        .navigationTitle("Garage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(CarPalColor.canvas, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Button { toolsOpen = true } label: {
                        Label("Advanced Tools", systemImage: "wrench.adjustable.fill")
                    }
                    Button(action: onTrips) {
                        Label("Trip History", systemImage: "road.lanes")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuOrder(.fixed)
                .accessibilityLabel("Actions")
                .accessibilityIdentifier("garage.actions")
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
        HStack { profile; Spacer() }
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
                if !vehicle.trim.isEmpty {
                    Text(vehicle.trim).font(.subheadline).foregroundStyle(CarPalColor.ink.opacity(0.72))
                }
            }
        }.buttonStyle(.plain).accessibilityHint("Edit vehicle details")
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
                title: "Vehicle Capability Scan",
                detail: "Find out which readings your car can share",
                systemImage: "dot.radiowaves.left.and.right",
                action: onCapabilities
            )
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

private struct GarageVehicle: View {
    @Query private var records: [TripRecord]
    let vehicle: VehicleDraft
    let tireDemo: Bool

    init(vehicleID: UUID, simulated: Bool, vehicle: VehicleDraft, tireDemo: Bool) {
        self.vehicle = vehicle
        self.tireDemo = tireDemo
        var query = FetchDescriptor<TripRecord>(predicate: #Predicate {
            $0.vehicleID == vehicleID && $0.simulated == simulated && $0.finished
        }, sortBy: [SortDescriptor(\TripRecord.start, order: .reverse)])
        query.fetchLimit = 1
        _records = Query(query)
    }

    var body: some View {
        NX300VehicleExploreView(vehicle: vehicle, tireDemo: tireDemo, trip: records.first?.trip)
    }
}
