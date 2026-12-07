import Foundation
import Testing
@testable import CarPal

struct DiagnosticParsingContractTests {
    @Test
    func decodesTroubleCodeResponseAndGroupsForDisplay() throws {
        let response = try JSONDecoder.carPalAPI().decode(
            APITroubleCodeParseResponse.self,
            from: Data(Self.troubleCodeFixture.utf8)
        )

        #expect(response.report.confirmed.map(\.code) == ["P0171"])
        #expect(response.report.pending.map(\.code) == ["P0300"])
        #expect(response.report.permanent.isEmpty)
        #expect(response.catalogVersion == "1.0.0")
    }

    @Test
    func decodesReadinessResponseForDisplay() throws {
        let response = try JSONDecoder.carPalAPI().decode(
            APIReadinessParseResponse.self,
            from: Data(Self.readinessFixture.utf8)
        )

        #expect(response.report.isMILOn)
        #expect(response.report.confirmedDTCCount == 1)
        #expect(response.report.ignitionType == .spark)
        #expect(response.report.monitors.first?.name == "Misfire")
    }

    @Test
    func rawELMResponsesEncodeWithVersionedBackendContract() throws {
        let request = APITroubleCodeParseRequest(
            responses: APIRawTroubleCodeResponses(
                confirmed: "43 01 71",
                pending: "NO DATA",
                permanent: "NO DATA"
            )
        )
        let object = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder.carPalAPI().encode(request)
            ) as? [String: Any]
        )

        #expect(object["schema_version"] as? String == "1")
        let responses = try #require(object["responses"] as? [String: String])
        #expect(responses["confirmed"] == "43 01 71")
    }

    @Test
    func decodesLiveManifestAndFiniteTransform() throws {
        let response = try JSONDecoder.carPalAPI().decode(
            APILiveDataManifestResponse.self,
            from: Data(Self.liveManifestFixture.utf8)
        )

        #expect(response.manifest.id == "1234567890abcdef")
        #expect(response.manifest.signals.first?.transform.kind == .unsigned16BE)
        #expect(response.manifest.signals.first?.command == "010C")
    }

    @Test
    func decodesUninterpretedMode06WithoutInventedValues() throws {
        let response = try JSONDecoder.carPalAPI().decode(
            APIMode06ParseResponse.self,
            from: Data(Self.mode06Fixture.utf8)
        )

        #expect(response.report.results.first?.status == .uninterpreted)
        #expect(response.report.results.first?.value == nil)
    }

    private static let troubleCodeFixture = """
        {
          "schema_version":"1",
          "catalog_version":"1.0.0",
          "codes":[
            {"code":"P0171","summary":"System too lean","state":"confirmed"},
            {"code":"P0300","summary":"Misfire","state":"pending"}
          ]
        }
        """

    private static let readinessFixture = """
        {
          "schema_version":"1",
          "is_mil_on":true,
          "confirmed_dtc_count":1,
          "ignition_type":"spark",
          "monitors":[{"id":"misfire","name":"Misfire","is_complete":true}]
        }
        """

    private static let liveManifestFixture = """
        {
          "schema_version":"1","manifest_id":"1234567890abcdef","catalog_version":"1.0.0",
          "profile_id":null,"profile_version":null,"limitations":[],
          "signals":[{"id":"engineRPM","mode":1,"pid":"0C","command":"010C",
            "response_mode":"41","name":"Engine RPM","unit":"rpm","byte_count":2,
            "transform":{"kind":"unsigned_16_be","scale":0.25,"offset":0},
            "precision":0,"poll_interval_ms":250}]
        }
        """

    private static let mode06Fixture = """
        {
          "schema_version":"1","catalog_version":"1.0.0",
          "results":[{"monitor_id":"A2","test_id":"0B","unit_and_scaling_id":"7F","name":null,"value":null,
            "minimum":null,"maximum":null,"unit":null,"status":"uninterpreted",
            "limitation":"No definition"}]
        }
        """
}
