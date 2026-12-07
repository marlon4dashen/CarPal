import Foundation
import SwiftData
import Testing
@testable import CarPal

@MainActor
struct ScanHistoryStoreTests {
    @Test
    func saveAndLoadPreserveStoredDecisionAndFindings() throws {
        let container = try makeContainer()
        let vehicleID = UUID()
        let result = makeResult(vehicleID: vehicleID, scannedAt: Date(timeIntervalSince1970: 1_000))
        let store = ScanHistoryStore(modelContext: container.mainContext)

        try store.save(result)

        let reloaded = ScanHistoryStore(modelContext: container.mainContext)
        try reloaded.load(vehicleID: vehicleID)

        #expect(reloaded.results == [result])
        #expect(reloaded.result(id: result.id) == result)
        #expect(reloaded.results.first?.quickAssessment == nil)
        #expect(reloaded.results.first?.score == 68)
    }

    @Test
    func quickAssessmentRetryPreservesOneImmutableSummary() throws {
        let container = try makeContainer()
        let vehicleID = UUID()
        let details = QuickAssessmentDetails(
            policyVersion: "1.0.0", context: .warmIdle, confidence: .moderate,
            evidence: [.init(id: "mil", title: "Check engine light", detail: "Off")]
        )
        let store = ScanHistoryStore(modelContext: container.mainContext)
        let result = makeResult(vehicleID: vehicleID, scannedAt: .now, quickAssessment: details)

        try store.save(result)
        try store.save(result)
        let conflicting = makeResult(
            vehicleID: vehicleID, scannedAt: result.scannedAt, id: result.id,
            quickAssessment: details, summary: "Conflicting summary"
        )
        #expect(throws: ScanHistoryStore.StoreError.self) { try store.save(conflicting) }

        let reloaded = ScanHistoryStore(modelContext: ModelContext(container))
        try reloaded.load(vehicleID: vehicleID)
        #expect(reloaded.results == [result])
        #expect(reloaded.results.first?.quickAssessment == details)
    }

    @Test
    func addingQuickAssessmentDataMigratesExistingOnDiskHistory() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("history.store")
        let result = makeResult(vehicleID: UUID(), scannedAt: Date(timeIntervalSince1970: 1_000))

        try writeLegacyHistory(result, to: storeURL)

        let schema = Schema([VehicleProfileEntity.self, ScanHistoryEntity.self])
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let store = ScanHistoryStore(modelContext: container.mainContext)
        try store.load(vehicleID: result.vehicleID)
        #expect(store.results == [result])
    }

    @Test
    func historyIsNewestFirstAndScopedToVehicle() throws {
        let container = try makeContainer()
        let vehicleID = UUID()
        let store = ScanHistoryStore(modelContext: container.mainContext)
        let older = makeResult(vehicleID: vehicleID, scannedAt: Date(timeIntervalSince1970: 1_000))
        let newer = makeResult(vehicleID: vehicleID, scannedAt: Date(timeIntervalSince1970: 2_000))
        let other = makeResult(vehicleID: UUID(), scannedAt: Date(timeIntervalSince1970: 3_000))

        try store.save(older)
        try store.save(other)
        try store.save(newer)
        try store.load(vehicleID: vehicleID)

        #expect(store.results.map(\.id) == [newer.id, older.id])
    }

    @Test
    func clearDeletesOnlyTheUnregisteredVehiclesHistory() throws {
        let container = try makeContainer()
        let vehicleID = UUID()
        let otherVehicleID = UUID()
        let store = ScanHistoryStore(modelContext: container.mainContext)
        try store.save(makeResult(vehicleID: vehicleID, scannedAt: .now))
        try store.save(makeResult(vehicleID: otherVehicleID, scannedAt: .now))
        try store.load(vehicleID: vehicleID)

        try store.clear(vehicleID: vehicleID)

        #expect(store.results.isEmpty)
        let entities = try container.mainContext.fetch(FetchDescriptor<ScanHistoryEntity>())
        #expect(entities.map(\.vehicleID) == [otherVehicleID])
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: ScanHistoryEntity.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func writeLegacyHistory(_ result: ScanResult, to storeURL: URL) throws {
        let schema = Schema([VehicleProfileEntity.self, LegacySchema.ScanHistoryEntity.self])
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        container.mainContext.insert(try LegacySchema.ScanHistoryEntity(result))
        try container.mainContext.save()
    }

    private func makeResult(
        vehicleID: UUID, scannedAt: Date, id: UUID = UUID(),
        quickAssessment: QuickAssessmentDetails? = nil,
        summary: String = "A diagnostic code was detected."
    ) -> ScanResult {
        ScanResult(
            id: id,
            vehicleID: vehicleID,
            scannedAt: scannedAt,
            status: .serviceSoon,
            score: quickAssessment == nil ? 68 : nil,
            completeness: 1,
            summary: summary,
            whyItMatters: "It should be inspected.",
            action: .arrangeDiagnosticInspection,
            findings: [AssessmentFinding(
                id: UUID(),
                title: "Engine code",
                detail: "P0171 was reported.",
                whyItMatters: "Fuel mixture may be affected.",
                severity: .attention,
                technicalDetail: "P0171"
            )],
            unavailableData: [],
            technicalSummary: "engineRPM: 750",
            blockingReason: nil,
            quickAssessment: quickAssessment
        )
    }
}

private enum LegacySchema {
    @Model
    final class ScanHistoryEntity {
        @Attribute(.unique) var id: UUID
        var vehicleID: UUID
        var scannedAt: Date
        var statusRawValue: String
        var score: Int?
        var completeness: Double
        var summary: String
        var whyItMatters: String
        var actionRawValue: String
        var findingsData: Data
        var unavailableData: Data
        var technicalSummary: String
        var blockingReason: String?

        @MainActor
        init(_ result: ScanResult) throws {
            id = result.id
            vehicleID = result.vehicleID
            scannedAt = result.scannedAt
            statusRawValue = result.status.rawValue
            score = result.score
            completeness = result.completeness
            summary = result.summary
            whyItMatters = result.whyItMatters
            actionRawValue = result.action.rawValue
            findingsData = try JSONEncoder().encode(result.findings)
            unavailableData = try JSONEncoder().encode(result.unavailableData)
            technicalSummary = result.technicalSummary
            blockingReason = result.blockingReason
        }
    }
}
