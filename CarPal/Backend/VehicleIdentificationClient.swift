import Foundation

nonisolated protocol VehicleIdentificationClient: Sendable {
    func decodeVehicle(
        _ request: APIVehicleDecodeRequest
    ) async throws -> APIVehicleDecodeResponse

    func resolveDiagnosticProfile(
        _ request: APIDiagnosticProfileResolveRequest
    ) async throws -> APIDiagnosticProfileResolveResponse
}

actor FixtureVehicleIdentificationClient: VehicleIdentificationClient {
    private let decodeResponse: APIVehicleDecodeResponse
    private let resolveResponse: APIDiagnosticProfileResolveResponse
    private(set) var decodeRequests: [APIVehicleDecodeRequest] = []
    private(set) var resolveRequests: [APIDiagnosticProfileResolveRequest] = []

    init(
        decodeResponse: APIVehicleDecodeResponse,
        resolveResponse: APIDiagnosticProfileResolveResponse
    ) {
        self.decodeResponse = decodeResponse
        self.resolveResponse = resolveResponse
    }

    func decodeVehicle(
        _ request: APIVehicleDecodeRequest
    ) async -> APIVehicleDecodeResponse {
        decodeRequests.append(request)
        return decodeResponse
    }

    func resolveDiagnosticProfile(
        _ request: APIDiagnosticProfileResolveRequest
    ) async -> APIDiagnosticProfileResolveResponse {
        resolveRequests.append(request)
        return resolveResponse
    }
}
