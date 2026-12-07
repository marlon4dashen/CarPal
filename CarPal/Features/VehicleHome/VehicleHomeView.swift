import SwiftUI

struct VehicleHomeView: View {
    let vehicle: VehicleDraft
    let adapterState: AdapterConnectionState
    let assessment: AssessmentPreview?
    var scanUnavailabilityReason: String? = nil
    let onCheckAdapter: () -> Void
    let onScan: () -> Void
    let onEdit: () -> Void
    let onHistory: () -> Void
    let onTroubleCodes: () -> Void
    let onReadiness: () -> Void
    let onFreezeFrame: () -> Void
    let onLiveData: () -> Void
    let onMode06: () -> Void
    let onSettings: () -> Void

    @State private var workspace: VehicleHomeWorkspace = .scans

    private var adapter: AdapterStatusPresentation {
        AdapterStatusPresentation(state: adapterState)
    }

    private var latestAssessment: VehicleHomeAssessmentPresentation {
        VehicleHomeAssessmentPresentation(assessment: assessment)
    }

    var body: some View {
        ZStack {
            CarPalCanvas()

            ScrollView {
                LazyVStack(spacing: CarPalSpacing.medium) {
                    VehicleHeroView(vehicle: vehicle)
                    vehicleIdentity
                    adapterCard
                    workspacePicker
                    workspaceContent
                }
                .padding(.horizontal, CarPalSpacing.medium)
                .padding(.top, CarPalSpacing.small)
                .padding(.bottom, CarPalSpacing.xLarge)
            }
        }
        .foregroundStyle(CarPalColor.ink)
        .navigationTitle("Garage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onSettings) {
                    Image(systemName: "gearshape.fill")
                        .foregroundStyle(CarPalColor.ink)
                }
                .accessibilityLabel("Settings")
            }
        }
    }

    private var workspacePicker: some View {
        Picker("Workspace", selection: $workspace) {
            ForEach(VehicleHomeWorkspace.allCases) { workspace in
                Text(workspace.title).tag(workspace)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityHint("Switches between vehicle scans and standalone diagnostic tools")
    }

    @ViewBuilder
    private var workspaceContent: some View {
        switch workspace {
        case .scans:
            assessmentCard
            actions
        case .diagnosticTools:
            diagnosticTools
        }
    }

    private var diagnosticTools: some View {
        VStack(spacing: CarPalSpacing.small) {
            if !adapterState.isReadyForScan {
                CarPalCard {
                    Label("Connect the adapter to use tools", systemImage: "bolt.horizontal.circle")
                        .font(.carPalBody.weight(.bold))
                    Text("Standalone tools read the vehicle directly and become available after the vehicle session is ready.")
                        .font(.carPalBody)
                        .foregroundStyle(CarPalColor.secondaryInk)
                        .padding(.top, CarPalSpacing.xSmall)
                }
            }

            diagnosticToolButton(
                title: "Trouble Codes",
                detail: "Read confirmed, pending, and permanent code states",
                systemImage: "exclamationmark.bubble.fill",
                action: onTroubleCodes
            )
            diagnosticToolButton(
                title: "Emissions Readiness",
                detail: "Check the MIL and supported monitor completion",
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
                detail: "Browse supported PIDs and graph a live signal",
                systemImage: "waveform.path.ecg",
                action: onLiveData
            )
            diagnosticToolButton(
                title: "ECU Self-Tests",
                detail: "Read safely interpreted Mode 06 monitor results",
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
        Button(action: action) {
            CarPalCard {
                HStack(spacing: CarPalSpacing.medium) {
                    Image(systemName: systemImage)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(CarPalColor.accent)
                        .frame(width: 42, height: 42)
                        .background(CarPalColor.accent.opacity(0.1))
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                        Text(title)
                            .font(.carPalBody.weight(.bold))
                            .foregroundStyle(CarPalColor.ink)
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(CarPalColor.secondaryInk)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: CarPalSpacing.small)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CarPalColor.secondaryInk)
                }
            }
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

    private var vehicleIdentity: some View {
        CarPalCard {
            HStack(alignment: .top, spacing: CarPalSpacing.medium) {
                VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                    Text(vehicleDescription)
                        .font(.carPalSection)

                    Text(vehicleDetails)
                        .font(.carPalBody)
                        .foregroundStyle(CarPalColor.secondaryInk)
                }

                Spacer(minLength: CarPalSpacing.small)

                Button("Edit", action: onEdit)
                    .font(.carPalBody.weight(.bold))
                    .foregroundStyle(CarPalColor.accent)
                    .accessibilityLabel("Edit \(vehicle.nickname)")
            }

            Divider()
                .padding(.vertical, CarPalSpacing.small)

            HStack(spacing: CarPalSpacing.medium) {
                CarPalMetric(
                    label: "Mileage",
                    value: formattedMileage,
                    systemImage: "gauge.with.dots.needle.33percent"
                )
                CarPalMetric(
                    label: "Fuel",
                    value: vehicle.fuelType.isEmpty ? "Not set" : vehicle.fuelType,
                    systemImage: "fuelpump.fill"
                )
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var adapterCard: some View {
        CarPalCard {
            HStack(spacing: CarPalSpacing.medium) {
                Image(systemName: adapter.systemImage)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(color(for: adapter.tone))
                    .frame(width: 45, height: 45)
                    .background(color(for: adapter.tone).opacity(0.11))
                    .clipShape(Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(adapter.title)
                        .font(.carPalBody.weight(.bold))
                    Text(adapter.detail)
                        .font(.carPalBody)
                        .foregroundStyle(CarPalColor.secondaryInk)
                }

                Spacer(minLength: CarPalSpacing.small)

                if adapterState == .searching {
                    ProgressView()
                        .tint(CarPalColor.warning)
                        .accessibilityLabel("Checking adapter connection")
                } else if let actionTitle = adapter.actionTitle {
                    Button(actionTitle, action: onCheckAdapter)
                        .font(.carPalBody.weight(.bold))
                        .foregroundStyle(CarPalColor.accent)
                        .buttonStyle(.plain)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var assessmentCard: some View {
        CarPalCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                    Text(assessmentTitle)
                        .font(.carPalEyebrow)
                        .foregroundStyle(CarPalColor.secondaryInk)
                    Text(latestAssessment.status)
                        .font(.carPalSection)
                        .foregroundStyle(color(for: latestAssessment.tone))
                }
                Spacer(minLength: CarPalSpacing.medium)
                Image(systemName: latestAssessment.kind == .unableToAssess
                      ? "questionmark.diamond.fill" : "waveform.path.ecg")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(color(for: latestAssessment.tone))
                    .accessibilityHidden(true)
            }

            if latestAssessment.kind != .noAssessment {
                Divider().padding(.vertical, CarPalSpacing.small)
                HStack(spacing: CarPalSpacing.medium) {
                    if let confidence = latestAssessment.confidence {
                        CarPalMetric(label: "Confidence", value: confidence, systemImage: "checkmark.shield")
                    }
                    CarPalMetric(label: "Last scan", value: latestAssessment.scanTime, systemImage: "clock.fill")
                }
            }

            Label(latestAssessment.nextAction, systemImage: nextActionIcon)
                .font(.carPalBody.weight(.medium))
                .padding(.top, CarPalSpacing.medium)
        }
        .accessibilityElement(children: .combine)
    }

    private var assessmentTitle: String {
        if latestAssessment.kind == .noAssessment || latestAssessment.isQuickAssessment {
            return "QUICK ASSESSMENT"
        }
        return "EARLIER SCAN"
    }

    private var actions: some View {
        VStack(spacing: CarPalSpacing.small) {
            Button(action: onScan) {
                Label("Quick Scan", systemImage: "waveform.path.ecg.rectangle")
            }
            .buttonStyle(CarPalPrimaryButtonStyle())
            .disabled(!adapterState.isReadyForScan || scanUnavailabilityReason != nil)
            .accessibilityHint(scanAccessibilityHint)
            .accessibilityIdentifier("quickScan.open")

            if let scanUnavailabilityReason {
                Text(scanUnavailabilityReason)
                    .font(.carPalBody)
                    .foregroundStyle(CarPalColor.secondaryInk)
            }

            Button(action: onHistory) {
                Label("View scan history", systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(CarPalQuietButtonStyle())
        }
    }

    private var vehicleDescription: String {
        [vehicle.modelYear, vehicle.make, vehicle.variant]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private var vehicleDetails: String {
        [vehicle.trim, vehicle.colour]
            .filter { !$0.isEmpty }
            .joined(separator: " | ")
    }

    private var formattedMileage: String {
        guard let value = Int(vehicle.mileage) else {
            return vehicle.mileage.isEmpty ? "Not set" : "\(vehicle.mileage) km"
        }

        return value.formatted(.number.grouping(.automatic)) + " km"
    }

    private var scanAccessibilityHint: String {
        if let scanUnavailabilityReason { return scanUnavailabilityReason }
        return adapterState.isReadyForScan
            ? "Opens the stationary Quick Scan"
            : "Check and connect the adapter before scanning"
    }

    private var nextActionIcon: String {
        switch latestAssessment.kind {
        case .noAssessment:
            "play.circle.fill"
        case .assessed:
            "arrow.right.circle.fill"
        case .unableToAssess:
            "arrow.clockwise.circle.fill"
        }
    }

    private func color(for tone: VehicleHomeTone) -> Color {
        switch tone {
        case .positive:
            CarPalColor.petrol
        case .caution:
            CarPalColor.warning
        case .critical:
            CarPalColor.danger
        case .neutral:
            CarPalColor.secondaryInk
        }
    }
}

struct VehicleHomeView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            preview(
                adapterState: .connected(name: "Veepeak OBDCheck BLE"),
                assessment: .sample
            )
            .previewDisplayName("Quick assessment")

            preview(
                adapterState: .disconnected,
                assessment: nil
            )
            .previewDisplayName("No assessment")

            preview(
                adapterState: .searching,
                assessment: AssessmentPreview(
                    status: .unableToAssess,
                    scannedAt: .now.addingTimeInterval(-600),
                    nextAction: "Scan again with the engine running",
                    quickStatus: "Unable to assess",
                    confidence: "Low"
                )
            )
            .previewDisplayName("Unable to assess")
        }
    }

    private static func preview(
        adapterState: AdapterConnectionState,
        assessment: AssessmentPreview?
    ) -> some View {
        NavigationStack {
            VehicleHomeView(
                vehicle: .lexusNXPreview,
                adapterState: adapterState,
                assessment: assessment,
                onCheckAdapter: {},
                onScan: {},
                onEdit: {},
                onHistory: {},
                onTroubleCodes: {},
                onReadiness: {},
                onFreezeFrame: {},
                onLiveData: {},
                onMode06: {},
                onSettings: {}
            )
        }
    }
}

enum VehicleHomeWorkspace: String, CaseIterable, Identifiable, Sendable {
    case scans
    case diagnosticTools

    var id: Self { self }

    var title: String {
        switch self {
        case .scans: "Scans"
        case .diagnosticTools: "Diagnostic Tools"
        }
    }
}
