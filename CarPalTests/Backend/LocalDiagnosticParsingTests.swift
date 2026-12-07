import Testing
@testable import CarPal

struct LocalDiagnosticParsingTests {
    @Test
    func bundledTroubleCodeCatalogPreservesEvidenceGroupsAndUnknownCodes() async throws {
        let client = LocalDiagnosticParsingClient()
        let result = try await client.parseTroubleCodes(APITroubleCodeParseRequest(responses: .init(
            confirmed: "7E8 04 43 01 71 00 00\n7E9 04 43 01 71 00 00",
            pending: "471234",
            permanent: "NO DATA"
        )))

        #expect(result.catalogVersion == "1.0.0")
        #expect(result.report.confirmed.map(\.code) == ["P0171"])
        #expect(result.report.confirmed.first?.summary == "System too lean (bank 1)")
        #expect(result.report.pending.first?.code == "P1234")
        #expect(result.report.pending.first?.summary == "Vehicle-reported diagnostic trouble code")
        #expect(result.report.permanent.isEmpty)

        await #expect(throws: DiagnosticCapabilityError.malformedResponse) {
            try await client.parseTroubleCodes(.init(responses: .init(
                confirmed: "4301", pending: "NO DATA", permanent: "NO DATA"
            )))
        }
    }

    @Test
    func localReadinessSeparatesIncompleteAndUnsupportedMonitors() async throws {
        let client = LocalDiagnosticParsingClient()
        let spark = try await client.parseReadiness(.init(response: "41 01 81 E0 A5 20"))
        let compression = try await client.parseReadiness(.init(response: "41 01 00 E8 50 10"))

        #expect(spark.isMILOn)
        #expect(spark.confirmedDTCCount == 1)
        #expect(spark.ignitionType == .spark)
        #expect(spark.monitors.filter { !$0.isComplete }.map(\.id) == ["evaporativeSystem"])
        #expect(compression.ignitionType == .compression)
        #expect(compression.monitors.filter { !$0.isComplete }.map(\.id) == ["boostPressure"])
        #expect(!compression.monitors.contains { $0.id == "evaporativeSystem" })

        await #expect(throws: DiagnosticCapabilityError.unsupported) {
            try await client.parseReadiness(.init(response: "NO DATA"))
        }
        await #expect(throws: DiagnosticCapabilityError.malformedResponse) {
            try await client.parseReadiness(.init(response: "41 01 80"))
        }
    }

    @Test
    func localLiveDataManifestUsesOnlyVehiclePIDsWithSupportedDecoders() async throws {
        let client = LocalDiagnosticParsingClient()
        let first = try await client.liveDataManifest(.init(
            supportedPIDs: ["0c", "0D", "FF"], supportedTransforms: [.unsigned16BE]
        ))
        let second = try await client.liveDataManifest(.init(
            supportedPIDs: ["0C"], supportedTransforms: [.unsigned16BE]
        ))

        #expect(first.signals.map(\.id) == ["engineRPM"])
        #expect(first.signals.first?.command == "010C")
        #expect(first.signals.first?.transform.kind == .unsigned16BE)
        #expect(first.manifestID == second.manifestID)
        #expect(first.manifestID == "3c4c3f9a5a9a361a")
    }

    @Test
    func localMode06RequiresKnownProfileBeforeApplyingLimits() async throws {
        let client = LocalDiagnosticParsingClient()
        let response = "46 01 01 0B 00 18 00 0A 00 32\n46 A2 0B 7F 00 18 00 0A 00 32"
        let catalogued = try await client.parseMode06(.init(response: response, profileID: "simulator-mode06"))
        let unprofiled = try await client.parseMode06(.init(response: response))

        #expect(catalogued.results.map(\.status) == [.pass, .uninterpreted])
        #expect(catalogued.results.first?.value == 24)
        #expect(catalogued.results.last?.value == nil)
        #expect(unprofiled.results.map(\.status) == [.uninterpreted, .uninterpreted])
        #expect(unprofiled.results.allSatisfy { $0.minimum == nil && $0.maximum == nil })
    }
}
