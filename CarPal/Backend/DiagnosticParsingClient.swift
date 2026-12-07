import Foundation

protocol DiagnosticParsingClient: Sendable {
    func parseTroubleCodes(
        _ request: APITroubleCodeParseRequest
    ) async throws -> APITroubleCodeParseResponse

    func parseReadiness(
        _ request: APIReadinessParseRequest
    ) async throws -> APIReadinessParseResponse

    func liveDataManifest(
        _ request: APILiveDataManifestRequest
    ) async throws -> APILiveDataManifestResponse

    func parseMode06(_ request: APIMode06ParseRequest) async throws -> APIMode06ParseResponse
}

actor FixtureDiagnosticParsingClient: DiagnosticParsingClient {
    private let troubleCodeResponse: APITroubleCodeParseResponse
    private let readinessResponse: APIReadinessParseResponse
    private let liveDataResponse: APILiveDataManifestResponse
    private let mode06Response: APIMode06ParseResponse
    private(set) var troubleCodeRequests: [APITroubleCodeParseRequest] = []
    private(set) var readinessRequests: [APIReadinessParseRequest] = []
    private(set) var liveDataManifestRequests: [APILiveDataManifestRequest] = []
    private(set) var mode06Requests: [APIMode06ParseRequest] = []

    init(
        troubleCodeResponse: APITroubleCodeParseResponse,
        readinessResponse: APIReadinessParseResponse,
        liveDataResponse: APILiveDataManifestResponse = APILiveDataManifestResponse(
            schemaVersion: "1", manifestID: "0000000000000000", catalogVersion: "fixture",
            profileID: nil, profileVersion: nil, signals: [], limitations: []
        ),
        mode06Response: APIMode06ParseResponse = APIMode06ParseResponse(
            schemaVersion: "1", catalogVersion: "fixture", results: []
        )
    ) {
        self.troubleCodeResponse = troubleCodeResponse
        self.readinessResponse = readinessResponse
        self.liveDataResponse = liveDataResponse
        self.mode06Response = mode06Response
    }

    func parseTroubleCodes(
        _ request: APITroubleCodeParseRequest
    ) -> APITroubleCodeParseResponse {
        troubleCodeRequests.append(request)
        return troubleCodeResponse
    }

    func parseReadiness(
        _ request: APIReadinessParseRequest
    ) -> APIReadinessParseResponse {
        readinessRequests.append(request)
        return readinessResponse
    }

    func liveDataManifest(
        _ request: APILiveDataManifestRequest
    ) -> APILiveDataManifestResponse {
        liveDataManifestRequests.append(request)
        return liveDataResponse
    }

    func parseMode06(_ request: APIMode06ParseRequest) -> APIMode06ParseResponse {
        mode06Requests.append(request)
        return mode06Response
    }
}
