import Foundation
import Observation

@MainActor
@Observable
final class QuickScanCoordinator {
    enum Outcome: Equatable {
        case ready
        case collecting(QuickScanStage)
        case interrupted(QuickScanInterruption)
        case readFailed
        case complete

        var isCollecting: Bool {
            if case .collecting = self { return true }
            return false
        }
    }

    private let sessionManager: AdapterSessionManager
    private let reader: any QuickScanReading
    private let vehicleID: UUID
    private let context: QuickScanVehicleContext
    private let simulated: Bool?
    private let engine = QuickAssessmentEngine()
    private(set) var outcome: Outcome = .ready

    init(
        sessionManager: AdapterSessionManager,
        reader: any QuickScanReading,
        vehicleID: UUID,
        simulated: Bool? = nil,
        context: QuickScanVehicleContext
    ) {
        self.sessionManager = sessionManager
        self.reader = reader
        self.vehicleID = vehicleID
        self.simulated = simulated
        self.context = context
    }

    func run() async -> ScanResult? {
        guard !outcome.isCollecting, outcome != .complete else { return nil }
        guard sessionManager.connectionState.isReadyForScan else {
            outcome = .interrupted(.connectionLost)
            return nil
        }
        outcome = .collecting(.checkingVehicle)

        do {
            let evidence = try await reader.readQuickScan(context: context) { [weak self] stage in
                await self?.show(stage)
            }
            try Task.checkCancellation()
            guard outcome.isCollecting else { return nil }
            guard sessionManager.connectionState.isReadyForScan else {
                throw QuickScanInterruption.connectionLost
            }
            outcome = .collecting(.assessing)
            let result = engine.assess(evidence: evidence, vehicleID: vehicleID, at: .now, simulated: simulated)
            outcome = .complete
            return result
        } catch is CancellationError {
            outcome = .ready
        } catch let interruption as QuickScanInterruption {
            outcome = .interrupted(interruption)
        } catch {
            outcome = sessionManager.connectionState.isReadyForScan ? .readFailed : .interrupted(.connectionLost)
        }
        return nil
    }

    func cancel() {
        guard outcome.isCollecting else { return }
        outcome = .ready
        sessionManager.disconnect()
    }

    private func show(_ stage: QuickScanStage) {
        guard outcome.isCollecting else { return }
        outcome = .collecting(stage)
    }
}
