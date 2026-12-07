import Testing
@testable import CarPal

struct LocalVehicleIdentificationTests {
    @Test
    func offlineChoiceNeverConsultsAnAvailableProvider() async throws {
        let provider = VINLookupStub(values: ["Make": "LEXUS", "Model": "NX 300"])
        let service = LocalVehicleIdentificationClient(provider: provider)
        let response = try await service.decodeVehicle(request(online: false))

        #expect(await provider.requestCount == 0)
        #expect(response.candidate.vin.source == .user)
        #expect(response.candidate.make.value == nil)
        #expect(response.eligibility.healthScan == .unsupported)
    }

    @Test
    func explicitOnlineLookupCanEnrichConfirmedProfileWithoutChangingVINSource() async throws {
        let provider = VINLookupStub(values: [
            "VIN": "JTJYARBZ0L2000001", "ModelYear": "2020", "ErrorCode": "0",
            "Make": "LEXUS", "Model": "NX", "Series": "NX 300",
            "EngineModel": "8AR-FTS", "FuelTypePrimary": "Gasoline", "DriveType": "N/A"
        ])
        let service = LocalVehicleIdentificationClient(provider: provider)
        let response = try await service.decodeVehicle(request(online: true))

        #expect(await provider.requestCount == 1)
        #expect(response.candidate.vin.source == .user)
        #expect(response.candidate.model.value == "NX 300")
        #expect(response.candidate.model.source == .vinDecoder)
        #expect(response.candidate.driveType.value == nil)
        #expect(response.eligibility.profileID == "lexus-nx300-2020-na")
    }

    @Test
    func partialOrUnavailableLookupFallsBackToOfflineSelection() async throws {
        for provider in [
            VINLookupStub(values: [
                "VIN": "JTJYARBZ0L2000001", "ModelYear": "2020", "ErrorCode": "6",
                "Make": "LEXUS", "Model": "NX 300", "EngineModel": "8AR-FTS", "FuelTypePrimary": "Gasoline"
            ]),
            VINLookupStub(values: [
                "ModelYear": "2020", "ErrorCode": "0", "Make": "LEXUS", "Model": "NX 300"
            ]),
            VINLookupStub(values: nil)
        ] {
            let service = LocalVehicleIdentificationClient(provider: provider)
            let response = try await service.decodeVehicle(request(online: true))

            #expect(response.candidate.make.value == nil)
            #expect(response.eligibility.healthScan == .unsupported)
            #expect(!response.decodeWarnings.isEmpty)
        }
    }

    @Test
    func explicitlyUnsupportedVehicleCannotGetScanEligibility() async throws {
        let provider = VINLookupStub(values: [
            "VIN": "JTJYARBZ0L2000001", "ModelYear": "2020", "ErrorCode": "0",
            "Make": "TOYOTA", "Model": "RAV4", "FuelTypePrimary": "Gasoline"
        ])
        let response = try await LocalVehicleIdentificationClient(provider: provider)
            .decodeVehicle(request(online: true))

        #expect(response.eligibility.quickScan == .unsupported)
        #expect(response.eligibility.healthScan == .unsupported)
        #expect(response.eligibility.limitations.first?.contains("outside the supported") == true)
    }

    private func request(online: Bool) -> APIVehicleDecodeRequest {
        APIVehicleDecodeRequest(
            vin: "JTJYARBZ0L2000001", modelYear: 2020,
            obdIdentity: .init(calibrationIDs: [], ecuNames: [], supportedModes: [1, 9]),
            adapter: .init(model: "veepeak-obdcheck-ble", protocol: nil, market: "CA"),
            vinSource: .user, usesOnlineLookup: online
        )
    }
}

private actor VINLookupStub: VehicleVINLookup {
    private let values: [String: String]?
    private(set) var requestCount = 0

    init(values: [String: String]?) { self.values = values }

    func lookup(vin: String, year: Int) throws -> [String: String] {
        requestCount += 1
        guard let values else { throw Failure.unavailable }
        return values
    }

    private enum Failure: Error { case unavailable }
}
