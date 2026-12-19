import SwiftUI

enum NX300VehicleRegion: String, CaseIterable, Identifiable, Hashable, Codable {
    case engine = "Engine"
    case emissions = "Emissions"
    case electrical = "Electrical"
    case tires = "Tires"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .engine: "engine.combustion.fill"
        case .emissions: "wind"
        case .electrical: "bolt.fill"
        case .tires: "circle.grid.2x2.fill"
        }
    }
    var summary: String {
        switch self {
        case .engine: "Existing codes and supported engine observations"
        case .emissions: "Readiness and supported ECU self-test evidence"
        case .electrical: "Control-module voltage only when reported"
        case .tires: "TPMS readings unavailable in this profile"
        }
    }
}

struct NX300VehicleExploreView: View {
    let vehicle: VehicleDraft
    let tireDemo: Bool
    @State private var interactive = false
    @State private var wheel = TirePosition.frontLeft
    @State private var sampleTime = Date()
    private var lowTire: TirePosition? {
        tireDemo ? TirePosition.allCases.first(where: { $0.isLow }) : nil
    }
    let result: ScanResult?
    let findings: [NX300VehicleRegion: [AssessmentFinding]]
    @State private var selectedRegion: NX300VehicleRegion?
    @State private var isModelLoading = true
    @State private var modelLoadError: String?
    @State private var cameraResetToken = 0
    @State private var hoodOpen = false

    private var supported: Bool { Self.supports(vehicle) }

    static func supports(_ vehicle: VehicleDraft) -> Bool {
        vehicle.make.caseInsensitiveCompare("Lexus") == .orderedSame
            && vehicle.model.caseInsensitiveCompare("NX") == .orderedSame
            && vehicle.modelYear == "2020"
            && vehicle.variant.caseInsensitiveCompare("NX 300") == .orderedSame
            && vehicle.fuelType.caseInsensitiveCompare("Gasoline") == .orderedSame
    }

    var body: some View {
        VStack(spacing: 0) {
            if supported {
                scene.overlay(alignment: .topTrailing) {
                    Button {
                        if interactive { hoodOpen = false }
                        interactive.toggle()
                    } label: {
                        Image(systemName: interactive ? "hand.tap.fill" : "hand.tap")
                            .font(.title3).foregroundStyle(interactive ? CarPalColor.onAccent : CarPalColor.ink)
                            .frame(width: 44, height: 44)
                            .background(interactive ? CarPalColor.accent : CarPalColor.ink.opacity(0.10), in: Circle())
                    }
                    .accessibilityLabel("Interactive")
                    .accessibilityValue(interactive ? "On" : "Off")
                    .padding(.trailing, 20)
                }
                if interactive {
                    if let lowTire {
                        Text("TPMS demo · \(lowTire.title) low · \(lowTire.demoPSI) psi")
                            .font(.subheadline.bold())
                    }
                    controls.padding(.horizontal, 20)
                    Text(hint).font(.caption).foregroundStyle(CarPalColor.ink.opacity(0.72))
                        .multilineTextAlignment(.center).padding(.horizontal)
                }
            } else {
                ContentUnavailableView("3D preview unavailable", systemImage: "car.side",
                    description: Text("The interactive model supports the 2020 Lexus NX 300 gasoline profile."))
            }
        }
        .sheet(item: $selectedRegion) { region in
            NavigationStack {
                ScrollView { detail(region).padding(22) }
                    .navigationTitle(region.rawValue)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { selectedRegion = nil } }
            }
                .foregroundStyle(Color.primary)
                .presentationDetents([region == .tires || findings[region] != nil ? .large : .medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var hint: String {
        if modelLoadError != nil { return "Use Systems to explore saved information." }
        if hoodOpen { return "Illustrative engine bay · Approximate positions only" }
        let issues = NX300VehicleRegion.allCases.filter { findings[$0] != nil }.map(\.rawValue)
        let cue = "Tap a component"
        return issues.isEmpty ? cue : "Inspect " + issues.joined(separator: ", ") + " · " + cue
    }

    private var scene: some View {
        ZStack {
            EllipticalGradient(colors: [CarPalColor.studio, .clear],
                               center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
            Ellipse().fill(.black.opacity(0.8)).frame(height: 35)
                .padding(.horizontal, 48).blur(radius: 15).offset(y: 94)
            if modelLoadError == nil {
                InteractiveVehicle3DView(
                    hoodOpen: hoodOpen, isLoading: $isModelLoading, loadError: $modelLoadError,
                    resetToken: $cameraResetToken, selectedRegion: $selectedRegion,
                    warningRegions: Set(findings.keys),
                    urgentRegions: Set(findings.filter { $0.value.contains { $0.severity == .urgent } }.keys),
                    interactive: interactive, lowTire: lowTire,
                    onTire: { position in
                        wheel = position
                        selectedRegion = .tires
                    }
                )
                .accessibilityLabel("2020 Lexus NX 300. Drag to rotate and pinch to zoom.")
                .accessibilityIdentifier("vehicle.3dScene")
            } else {
                VStack {
                    VehicleImageRenderer(asset: VehicleVisualCatalog.asset(for: vehicle),
                        paintColor: LexusVehicleCatalogRepository.shared.renderColor(for: vehicle.colour))
                    Text("3D model unavailable").font(.caption)
                }
            }
            if isModelLoading { ProgressView("Loading vehicle model").tint(.primary) }
        }.aspectRatio(1.34, contentMode: .fit).frame(maxHeight: 310)
    }

    private var controls: some View {
        HStack {
            if modelLoadError == nil {
                Button { hoodOpen.toggle() } label: {
                    Label(hoodOpen ? "Close hood" : "Open hood", systemImage: "car.side.front.open")
                        .frame(minHeight: 44)
                }.disabled(isModelLoading)
            }
            Spacer()
            Menu {
                ForEach(NX300VehicleRegion.allCases) { region in
                    if region == .tires {
                        Menu("Tires") {
                            ForEach(TirePosition.allCases) { position in
                                Button(position.title + (position == lowTire ? " · Low (demo)" : "")) {
                                    wheel = position
                                    selectedRegion = .tires
                                }
                            }
                        }
                    } else {
                    let warns = findings[region] != nil
                    Button { selectedRegion = region } label: {
                        Label(region.rawValue + (warns ? " warning" : ""),
                              systemImage: warns ? "exclamationmark.triangle.fill" : region.symbol)
                    }
                    }
                }
            } label: {
                Label("Systems", systemImage: "square.grid.2x2").frame(minHeight: 44)
            }.accessibilityLabel("Systems")
            Spacer()
            if modelLoadError == nil {
                Button {
                    hoodOpen = false
                    cameraResetToken += 1
                } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44)
                }.accessibilityLabel("Reset view").disabled(isModelLoading)
            }
        }.font(.subheadline.weight(.medium)).buttonStyle(.plain).tint(.primary)
    }

    private func detail(_ region: NX300VehicleRegion) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if region == .tires {
                TirePanel(wheel: $wheel, demo: tireDemo, time: sampleTime)
            } else if let result, let items = findings[region] {
                Label(result.action.title, systemImage: "exclamationmark.triangle.fill")
                    .font(.title3.bold()).foregroundStyle(.primary)
                ForEach(items) { finding in
                    Divider()
                    Text(finding.title).font(.headline)
                    Text(finding.detail).font(.body.weight(.medium))
                    Text(finding.whyItMatters).foregroundStyle(.secondary)
                }
                DisclosureGroup("Technical details") {
                    ForEach(items) { Text($0.technicalDetail).padding(.vertical, 5) }
                }
            } else {
                Label(region.summary, systemImage: region.symbol).font(.headline)
                switch region {
                case .tires:
                    EmptyView()
                case .electrical:
                    Text("Control-module voltage is not a battery health measurement.")
                case .engine:
                    Text("Open Trouble Codes in Advanced Tools to check for engine codes. Fuel consumption is unavailable.")
                case .emissions:
                    Text("Check monitor completion in Emissions Readiness. This view does not initiate an OBD scan.")
                }
            }
            if let result, region != .tires {
                ForEach(readings(region, result)) { reading in
                    LabeledContent(reading.title, value: reading.detail)
                }
                Divider()
                Text("Saved \(result.quickAssessment == nil ? "scan" : "Quick Scan") · \(result.scannedAt.formatted())")
                    .font(.subheadline.weight(.medium))
                if let quick = result.quickAssessment {
                    Text("Confidence · \(quick.confidence.rawValue)").font(.subheadline)
                }
                if !result.unavailableData.isEmpty {
                    DisclosureGroup("Scan limitations") {
                        ForEach(result.unavailableData.indices, id: \.self) { index in
                            Text(result.unavailableData[index]).padding(.vertical, 5)
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func readings(_ region: NX300VehicleRegion, _ result: ScanResult) -> [QuickAssessmentEvidenceItem] {
        (result.quickAssessment?.evidence ?? []).filter { item in
            switch region {
            case .electrical: item.id.hasSuffix("-controlModuleVoltage")
            case .engine: item.id.hasSuffix("-engineRPM") || item.id.hasSuffix("-coolantTemperature")
            case .emissions: item.id == "readiness"
            case .tires: false
            }
        }
    }
}
