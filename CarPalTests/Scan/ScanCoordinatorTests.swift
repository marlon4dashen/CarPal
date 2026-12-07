import Foundation
import Testing
@testable import CarPal

@MainActor
struct QuickScanCoordinatorTests {
    @Test
    func quickScanRequiresAReadyAdapter() async {
        let adapter = ScriptedMockAdapter(scenario: .healthy, delay: .zero)
        let sessionManager = AdapterSessionManager(client: adapter, initializer: adapter)
        let reader = QuickReaderStub(outcome: .success(QuickScanEvidence()))
        let coordinator = makeCoordinator(sessionManager: sessionManager, reader: reader)

        #expect(await coordinator.run() == nil)
        #expect(coordinator.outcome == .interrupted(.connectionLost))
        #expect(await reader.readCount == 0)
    }

    @Test
    func quickScanPublishesCompletedInsufficientEvidenceForHistory() async throws {
        let adapter = ScriptedMockAdapter(scenario: .healthy, delay: .zero)
        let sessionManager = AdapterSessionManager(client: adapter, initializer: adapter)
        _ = try await sessionManager.prepareConnection()
        let reader = QuickReaderStub(outcome: .success(QuickScanEvidence()))
        let coordinator = makeCoordinator(sessionManager: sessionManager, reader: reader)

        let result = try #require(await coordinator.run())
        #expect(result.status == .unableToAssess)
        #expect(result.quickAssessment != nil)
        #expect(result.score == nil)
        #expect(coordinator.outcome == .complete)
        #expect(await coordinator.run() == nil)
        #expect(await reader.readCount == 1)
    }

    @Test
    func quickScanPublishesNoResultOnMotionOrMismatchedVIN() async throws {
        for reason in [QuickScanInterruption.vehicleMoving, .differentVehicle] {
            let adapter = ScriptedMockAdapter(scenario: .healthy, delay: .zero)
            let sessionManager = AdapterSessionManager(client: adapter, initializer: adapter)
            _ = try await sessionManager.prepareConnection()
            let reader = QuickReaderStub(outcome: .failure(reason))
            let coordinator = makeCoordinator(sessionManager: sessionManager, reader: reader)

            #expect(await coordinator.run() == nil)
            #expect(coordinator.outcome == .interrupted(reason))
        }
    }

    private func makeCoordinator(
        sessionManager: AdapterSessionManager, reader: any QuickScanReading
    ) -> QuickScanCoordinator {
        QuickScanCoordinator(
            sessionManager: sessionManager,
            reader: reader,
            vehicleID: UUID(),
            context: .init(savedVIN: nil, profileID: nil, profileVersion: nil)
        )
    }
}

private actor QuickReaderStub: QuickScanReading {
    let outcome: Result<QuickScanEvidence, QuickScanInterruption>
    private(set) var readCount = 0

    init(outcome: Result<QuickScanEvidence, QuickScanInterruption>) {
        self.outcome = outcome
    }

    func readQuickScan(
        context: QuickScanVehicleContext,
        progress: @escaping @Sendable (QuickScanStage) async -> Void
    ) async throws -> QuickScanEvidence {
        readCount += 1
        await progress(.checkingTroubleCodes)
        return try outcome.get()
    }
}
