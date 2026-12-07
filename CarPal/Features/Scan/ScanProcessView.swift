import SwiftUI

struct ScanProcessView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator: QuickScanCoordinator
    @State private var scanTask: Task<Void, Never>?
    @State private var confirmsCancellation = false
    @State private var unsavedResult: ScanResult?
    @State private var saveFailed = false

    let onComplete: (ScanResult) throws -> Void

    init(coordinator: QuickScanCoordinator, onComplete: @escaping (ScanResult) throws -> Void) {
        _coordinator = State(initialValue: coordinator)
        self.onComplete = onComplete
    }

    var body: some View {
        ZStack {
            CarPalCanvas()
            ScrollView {
                VStack(spacing: CarPalSpacing.medium) {
                    if confirmsCancellation {
                        message("Cancel Quick Scan?", "Ending the scan discards this assessment.")
                        Button("End scan", role: .destructive) {
                            unsavedResult = nil
                            cancel()
                            dismiss()
                        }
                        .buttonStyle(CarPalPrimaryButtonStyle())
                        Button(unsavedResult == nil ? "Keep scanning" : "Keep assessment") {
                            confirmsCancellation = false
                            if let unsavedResult { save(unsavedResult) }
                        }
                        .buttonStyle(CarPalQuietButtonStyle())
                    } else if saveFailed {
                        message("Couldn’t save the assessment", "Try saving again while this result is available.")
                        Button("Retry save") {
                            if let unsavedResult { save(unsavedResult) }
                        }
                        .buttonStyle(CarPalPrimaryButtonStyle())
                    } else {
                        scanContent
                    }
                }
                .padding(CarPalSpacing.medium)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(CarPalColor.ink)
        .navigationTitle("Quick Scan")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(coordinator.outcome.isCollecting || confirmsCancellation)
        .onDisappear { cancel() }
    }

    @ViewBuilder
    private var scanContent: some View {
        switch coordinator.outcome {
        case .ready:
            CarPalCard {
                Label("Park before scanning", systemImage: "parkingsign.circle")
                    .font(.carPalSection)
                Text("Keep the vehicle stationary with the ignition on. CarPal will read trouble codes, emissions monitors, and a short snapshot of live data.")
                    .font(.carPalBody)
                    .foregroundStyle(CarPalColor.secondaryInk)
                    .padding(.top, CarPalSpacing.xSmall)
            }
            Button("I’m parked. Start scan", action: start)
                .buttonStyle(CarPalPrimaryButtonStyle())
                .accessibilityIdentifier("quickScan.confirmStart")
        case let .collecting(stage):
            CarPalCard {
                HStack(spacing: CarPalSpacing.medium) {
                    ProgressView().tint(CarPalColor.accent)
                    VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                        Text(stage.title).font(.carPalSection)
                        Text("Keep the vehicle parked and the adapter connected.")
                            .font(.carPalBody)
                            .foregroundStyle(CarPalColor.secondaryInk)
                    }
                }
            }
            Button("Cancel scan") { confirmsCancellation = true }
                .buttonStyle(CarPalQuietButtonStyle())
        case let .interrupted(interruption):
            message(interruption.title, interruption.guidance)
            Button("Back to vehicle") { dismiss() }
                .buttonStyle(CarPalPrimaryButtonStyle())
        case .readFailed:
            message("Vehicle data unavailable", "Check the adapter connection, then try another Quick Scan.")
            Button("Back to vehicle") { dismiss() }
                .buttonStyle(CarPalPrimaryButtonStyle())
        case .complete:
            ProgressView("Saving assessment")
        }
    }

    private func message(_ title: String, _ detail: String) -> some View {
        CarPalCard {
            Label(title, systemImage: "exclamationmark.triangle")
                .font(.carPalSection)
            Text(detail)
                .font(.carPalBody)
                .foregroundStyle(CarPalColor.secondaryInk)
                .padding(.top, CarPalSpacing.xSmall)
        }
    }

    private func start() {
        guard scanTask == nil else { return }
        scanTask = Task {
            defer { scanTask = nil }
            guard let result = await coordinator.run(), !Task.isCancelled else { return }
            if confirmsCancellation {
                unsavedResult = result
            } else {
                save(result)
            }
        }
    }

    private func save(_ result: ScanResult) {
        do {
            try onComplete(result)
            unsavedResult = nil
            saveFailed = false
        } catch {
            unsavedResult = result
            saveFailed = true
        }
    }

    private func cancel() {
        scanTask?.cancel()
        coordinator.cancel()
    }
}
