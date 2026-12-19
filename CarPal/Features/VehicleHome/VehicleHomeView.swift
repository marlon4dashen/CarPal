import SwiftUI

struct VehicleHomeView: View {
    let vehicle: VehicleDraft
    let adapterState: AdapterConnectionState
    let tireDemo: Bool
    let tireDemoScans: Set<UUID>
    let result: ScanResult?
    let onReport: (UUID) -> Void
    var scanUnavailabilityReason: String? = nil
    let onCheckAdapter: () -> Void
    let onScan: () -> Void
    let onEdit: () -> Void
    var onTrips: () -> Void = {}
    let onHistory: () -> Void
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
                NX300VehicleExploreView(vehicle: vehicle, tireDemo: tireDemo, result: result, findings: result?.garageFindings ?? [:])
                assessmentPanel.padding(.horizontal, 20)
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
        HStack(spacing: 6) {
            Circle().fill(adapterState.isReadyForScan ? Color.mint : Color.gray).frame(width: 7, height: 7)
            Text(adapter.title).font(.caption.weight(.medium))
        }.padding(.horizontal, 12).padding(.vertical, 9)
            .background(CarPalColor.ink.opacity(0.08), in: Capsule())
    }

    private var assessmentPanel: some View {
        VStack(spacing: 16) {
            Divider().overlay(CarPalColor.ink.opacity(0.2))
            if let result {
                Button { onReport(result.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(tireDemo ? "Saved OBD scan" : (result.quickAssessment == nil ? "Saved scan" : "Saved Quick Scan"))
                                Text(result.scannedAt, format: .relative(presentation: .named))
                            }.font(.caption).foregroundStyle(CarPalColor.ink.opacity(0.74))
                            if tireDemoScans.contains(result.id) {
                                Label("Low tire pressure · Demo", systemImage: "tirepressure")
                                    .font(.headline)
                            }
                            Label(tireDemo ? "OBD · " + result.displayStatus : result.displayStatus, systemImage: result.garageFindings.isEmpty
                                  ? "waveform.path.ecg" : "exclamationmark.triangle.fill")
                                .font(.title2.bold())
                                .foregroundStyle(statusColor(result.status))
                            if !tireDemoScans.contains(result.id) || result.action != .noImmediateAction {
                                Text(result.action.title).font(.subheadline)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint("Open saved report")
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text("No scan yet").font(.title2.bold())
                    Text(adapterState.isReadyForScan ? "Run a Quick Scan to see findings on your vehicle." : "Connect your adapter to run a Quick Scan.")
                        .font(.subheadline).foregroundStyle(CarPalColor.ink.opacity(0.76))
                }.frame(maxWidth: .infinity, alignment: .leading)
            }

            if let reason = scanUnavailabilityReason {
                Text(reason).font(.callout)
            }
            if !adapterState.isReadyForScan && (result != nil || adapterState != .notChecked) {
                Text(adapter.detail).font(.subheadline).foregroundStyle(CarPalColor.ink.opacity(0.76))
            }
            if let title = adapter.actionTitle {
                Button(action: onCheckAdapter) {
                    Label("Connect adapter", systemImage: "bolt.horizontal.circle")
                }.buttonStyle(GarageActionStyle(color: ice)).accessibilityLabel(title)
            } else {
                Button(action: onScan) {
                    Label("Quick Scan", systemImage: "waveform.path.ecg")
                }
                .buttonStyle(GarageActionStyle(color: ice))
                .disabled(!adapterState.isReadyForScan || scanUnavailabilityReason != nil)
                .accessibilityIdentifier("quickScan.open")
            }
            HStack(spacing: 24) {
                Button(action: onTrips) {
                    Label("Trips", systemImage: "road.lanes")
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                }.accessibilityIdentifier("trips.open").buttonStyle(.plain)
                Button(action: onHistory) {
                    Label("Scan history", systemImage: "clock.arrow.circlepath")
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                }.accessibilityLabel("View scan history").buttonStyle(.plain)
            }
        }
    }

    private func statusColor(_ status: AssessmentStatus) -> Color {
        switch status {
        case .urgentWarning: CarPalColor.danger
        case .attentionRecommended, .serviceSoon: CarPalColor.warning
        case .partial, .unableToAssess: CarPalColor.ink
        case .excellent, .good: ice
        }
    }

    private var diagnosticTools: some View {
        VStack(spacing: CarPalSpacing.small) {
            if !adapterState.isReadyForScan {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Connect the adapter to use tools", systemImage: "bolt.horizontal.circle")
                        .font(.carPalBody.weight(.bold))
                    Text(adapter.detail).foregroundStyle(CarPalColor.ink.opacity(0.76))
                    if let title = adapter.actionTitle {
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
