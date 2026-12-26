import SwiftUI

struct CapabilityScanView: View {
    let integration: VehicleIntegration
    let vehicle: VehicleDraft
    let vin: String
    let vehicleID: UUID
    @Environment(\.modelContext) private var context
    let simulated: Bool
    let matchesDiagnosticProfile: Bool
    @Binding var scanning: Bool
    @Environment(\.scenePhase) private var phase
    @State private var task: Task<Void, Never>?
    @State private var report: CapabilityScan?
    @State private var failure: String?
    @State private var expanded = false
    private var clusterEligible: Bool { matchesDiagnosticProfile && NX300VehicleExploreView.supports(vehicle) }
    private var clusterHelp: some View {
        CarPalInfo(title: "How to compare dashboard range", message: "While parked, note the range and average fuel use on your dashboard, along with the time. Compare them with your exported scan. Even matching numbers can’t confirm what the cluster reading means.")
    }
    private var manager: AdapterSessionManager { integration.sessionManager }
    private var connected: Bool { manager.connectionState.isReadyForScan }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label((simulated ? "Simulation · " : "") + "\(vehicle.modelYear) \(vehicle.make) \(vehicle.variant.isEmpty ? vehicle.model : vehicle.variant)", systemImage: "car.fill")
                    .font(.headline)
                if !connected {
                    Label("Reconnect your adapter in Settings to start.", systemImage: "bolt.slash")
                }
                if let failure { Text(failure).foregroundStyle(CarPalColor.warning) }
                if task != nil {
                    CarPalCard {
                        VStack(alignment: .leading, spacing: 12) {
                            if let report {
                                let finding = report.planned.isEmpty
                                let count = report.cluster?.count ?? (finding ? report.pages.count : report.checks.count)
                                let total = report.cluster == nil ? (finding ? 8 : report.planned.count) : 4
                                Text(report.cluster != nil ? "Checking Lexus readings…" : finding ? "Finding available readings" : "Checking readings").font(.headline)
                                ProgressView(value: Double(count), total: Double(total))
                                Text("\(count) of \(total)").monospacedDigit()
                            } else { ProgressView("Checking your car") }
                            Button("Stop") { task?.cancel() }.buttonStyle(.bordered).controlSize(.large)
                                .accessibilityIdentifier("capability.stop")
                        }
                    }
                } else {
                    if let report {
                        Text(title(report.state)).font(.title2.bold())
                        if !report.pages.isEmpty {
                            results(report)
                        }
                    } else if connected {
                        CarPalCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Adapter connected", systemImage: "checkmark.circle").foregroundStyle(CarPalColor.accent)
                                Text("See which readings your car can share, including fuel use. This check won’t change any settings.")
                            }
                        }
                    }
                    Text(report == nil ? "Stay parked with the car on. Keep CarPal open until the scan finishes." : "To scan again, park with the car on and keep CarPal open.")
                        .font(.callout).foregroundStyle(CarPalColor.secondaryInk)
                    Button(action: start) {
                        Label(report == nil ? "Start scan" : "Scan again", systemImage: "waveform.path.ecg")
                    }.buttonStyle(CarPalPrimaryButtonStyle()).disabled(!connected)
                        .accessibilityIdentifier("capability.start")
                }
            }.padding()
        }.background(CarPalCanvas()).navigationTitle("Vehicle Capability Scan")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { task?.cancel() }
            .onChange(of: phase) { _, new in if new != .active { task?.cancel() } }
            .onChange(of: vehicleID) { _, _ in task?.cancel() }
            .onChange(of: manager.connectionGeneration) { _, _ in task?.cancel() }
            .onChange(of: connected) { _, ready in if !ready { task?.cancel() } }
    }

    private func title(_ state: CapabilityScan.State) -> String {
        switch state {
        case .complete: "Scan complete"
        case .moving: "Scan stopped. Park before trying again."
        case .speedUnknown: "We couldn’t confirm the car was stopped."
        case .disconnected: "Connection lost. Reconnect and try again."
        default: "Scan stopped"
        }
    }

    @ViewBuilder private func results(_ scan: CapabilityScan) -> some View {
        let replies = scan.checks.filter(\.received)
        let direct = replies.first { $0.pid == 0x5E }
        let air = replies.first { $0.pid == 0x10 }
        let tank = replies.first { $0.pid == 0x2F }
        Text(scan.date.formatted()).font(.caption).foregroundStyle(CarPalColor.secondaryInk)
        CarPalCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("Fuel use", systemImage: "fuelpump.fill").font(.headline).foregroundStyle(CarPalColor.accent)
                if let direct {
                    Text("Your car shared its fuel use at this moment.")
                    if let value = direct.value { Text(value).font(.title2.bold()) }
                    if !scan.advertised.contains(0x5E) {
                        Text("The car didn’t list this reading. Trips may still miss it.")
                    }
                } else if air != nil {
                    Text("Your car shared air flow. That may help estimate fuel use, but we can’t calculate litres yet.")
                } else if scan.state == .complete {
                    Text("We didn’t get a direct fuel reading or air flow this time.")
                } else { Text("The fuel check is incomplete.") }
                if let value = tank?.value { Label("Tank level · \(value)", systemImage: "gauge.with.dots.needle.50percent") }
            }
        }
        if let cluster = scan.cluster {
            CarPalCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Lexus readings").font(.headline)
                        Spacer()
                        clusterHelp
                    }
                    Text("Dashboard range unavailable").font(.headline)
                    if cluster.isEmpty {
                        Text("No Lexus readings completed.")
                    } else if cluster.allSatisfy({ $0.outcome == .unsupportedProtocol }) {
                        Text("This car’s connection type doesn’t support these checks.")
                    } else {
                        Text("The readings may help investigate fuel use. Their meaning remains unverified.")
                        ForEach(Array(cluster.enumerated()), id: \.offset) { _, reply in
                            Divider()
                            ViewThatFits(in: .horizontal) {
                                HStack {
                                    Text(reply.label).font(.subheadline.bold())
                                    Spacer()
                                    Text(clusterStatus(reply.outcome)).font(.subheadline)
                                }.fixedSize(horizontal: true, vertical: false)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(reply.label).font(.subheadline.bold())
                                    Text(clusterStatus(reply.outcome)).font(.subheadline)
                                }
                            }
                        }
                        if let first = cluster.first, let last = cluster.last {
                            Text(first.time.formatted(date: .abbreviated, time: .complete) +
                                 " – " + last.time.formatted(date: .omitted, time: .complete))
                                .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                        }
                    }
                }
            }
        }
        CarPalCard {
            VStack(alignment: .leading, spacing: 10) {
                if scan.pages.contains(where: \.received) {
                    Text("\(scan.advertised.count) readings listed").font(.headline)
                } else {
                    Text("We couldn’t read the car’s list.").font(.headline)
                }
                if scan.checks.isEmpty {
                    Text("Stopped before testing individual readings.")
                } else {
                    Text("\(replies.count) replies from \(scan.checks.count) checks")
                }
                Text("Extra checks include fuel readings. A reply doesn’t guarantee trip tracking.")
                    .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                Button { expanded.toggle() } label: {
                    Label(expanded ? "Hide readings" : "All readings", systemImage: expanded ? "chevron.up" : "chevron.down")
                }.accessibilityIdentifier("capability.list")
                if expanded {
                    ForEach(scan.advertised.union(scan.checks.map(\.pid)).sorted(), id: \.self) { pid in
                        let reply = scan.checks.first { $0.pid == pid }
                        Divider()
                        Text(ParameterNames.names[pid] ?? "Other reading").font(.subheadline.bold())
                        Text(String(format: "01%02X", pid) + " · " + (scan.advertised.contains(pid) ? "Listed" : "Extra check") + " · " + status(reply))
                            .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                    }
                }
            }
        }
        DiagnosticExportButton(title: "Export scan", caption: "Includes time, standard sensor codes and response bytes." + (scan.cluster == nil ? "" : " Includes the Lexus requests and results.") + " No VIN or location.", filename: "CarPal-capabilities") {
            try scan.data()
        }.accessibilityIdentifier("capability.export")
    }

    private func status(_ reply: CapabilityScan.Reply?) -> String {
        guard let reply else { return "Not checked" }
        switch reply.outcome {
        case .received: return reply.value ?? "Reply received"
        case .noData: return "No data"
        case .timeout: return "Timed out"
        case .malformed: return "Unreadable reply"
        case .interrupted: return "Interrupted"
        case .rejected: return "Request declined"
        case .unsupportedProtocol: return "Connection type not supported"
        }
    }

    private func clusterStatus(_ outcome: CapabilityScan.Outcome) -> String {
        switch outcome {
        case .received: "Reply received"
        case .noData: "No data this time"
        case .malformed: "Unreadable reply"
        case .rejected: "Request declined"
        case .timeout: "Timed out"
        case .interrupted: "Interrupted"
        case .unsupportedProtocol: "This car’s connection type doesn’t support this check."
        }
    }

    private func start() {
        guard task == nil, connected else { return }
        report = nil
        failure = nil
        expanded = false
        let generation = manager.connectionGeneration
        let includeCluster = clusterEligible
        scanning = true
        task = Task { @MainActor in
            defer { task = nil; scanning = false }
            do {
                if !simulated {
                    let identity = try await integration.identityReader.readVehicleIdentity()
                    guard TripMonitor.identityProblem(identity.vin, expected: vin.uppercased()) == nil else {
                        failure = "We couldn’t match this car to your garage. Check the selected vehicle and connection."
                        return
                    }
                }
                try Task.checkCancellation()
                guard generation == manager.connectionGeneration, connected,
                      let reader = integration.liveDataReader as? any CapabilityScanning else {
                    failure = "Reconnect your adapter and try again."
                    return
                }
                let result = try await reader.scanCapabilities(simulated: simulated, checkCluster: includeCluster) { [self] snapshot in
                    await MainActor.run { self.report = snapshot }
                }
                report = result
                if !Task.isCancelled, connected, generation == manager.connectionGeneration, result.state == .complete {
                    do {
                        try GarageReadings.save(result.checks, vehicle: vehicleID, simulated: simulated, context: context)
                    } catch {
                        failure = "Scan complete. CarPal couldn’t save the new Garage readings."
                    }
                }
            } catch is CancellationError {
                report = CapabilityScan(simulated: simulated, state: .stopped)
            } catch { failure = "We couldn’t reach your car. Check the adapter and try again." }
        }
    }
}
