import Foundation

nonisolated protocol VehicleVINLookup: Sendable {
    func lookup(vin: String, year: Int) async throws -> [String: String]
}

nonisolated struct LocalVehicleIdentificationClient: VehicleIdentificationClient {
    private let provider: (any VehicleVINLookup)?
    private let vehicles = LexusVehicleCatalogRepository.shared

    init(provider: (any VehicleVINLookup)? = nil) {
        self.provider = provider
    }

    var allowsOnlineLookup: Bool { provider != nil }

    func decodeVehicle(_ request: APIVehicleDecodeRequest) async throws -> APIVehicleDecodeResponse {
        let vin = request.vin.uppercased()
        guard request.vin.utf8.count == 17, request.vin.utf8.allSatisfy({ $0 < 128 }),
              vin.utf8.allSatisfy({ byte in
                  (48...57).contains(byte) || ((65...90).contains(byte) && ![73, 79, 81].contains(byte))
              }),
              (1981...2100).contains(request.modelYear) else {
            throw IdentificationError.invalidInput
        }

        var values = [String: String]()
        var warnings = [String]()
        if request.usesOnlineLookup == true, let provider {
            do {
                let decoded = try await provider.lookup(vin: vin, year: request.modelYear)
                if Self.cleaned(decoded["VIN"])?.uppercased() != vin {
                    warnings.append("The lookup could not verify the VIN. Choose the vehicle from the offline catalog.")
                } else if Self.cleaned(decoded["ModelYear"]).flatMap(Int.init) != request.modelYear {
                    warnings.append("The lookup could not verify the model year. Confirm your year and choose the vehicle from the offline catalog.")
                } else if Self.cleaned(decoded["ErrorCode"]) != "0" {
                    warnings.append("NHTSA could not confirm the VIN match. Choose the vehicle from the offline catalog.")
                } else {
                    values = decoded
                }
            } catch {
                try Task.checkCancellation()
                warnings.append("NHTSA lookup is unavailable. You can still register from the offline catalog.")
            }
        }
        let candidate = makeCandidate(request: request, vin: vin, values: values)
        if !values.isEmpty, candidate.make.value == nil || candidate.model.value == nil {
            warnings.append("The lookup did not identify an exact vehicle. Choose the vehicle from the offline catalog.")
        }
        let eligibility = try await resolveDiagnosticProfile(.init(
            identity: candidate, obdIdentity: request.obdIdentity, adapter: request.adapter
        ))
        return APIVehicleDecodeResponse(
            schemaVersion: "1", candidate: candidate, decodeWarnings: warnings, eligibility: eligibility.eligibility
        )
    }

    func resolveDiagnosticProfile(
        _ request: APIDiagnosticProfileResolveRequest
    ) async throws -> APIDiagnosticProfileResolveResponse {
        APIDiagnosticProfileResolveResponse(
            schemaVersion: "1", eligibility: try DiagnosticProfileRegistry.bundled.get().resolve(request)
        )
    }

    private func makeCandidate(
        request: APIVehicleDecodeRequest,
        vin: String,
        values: [String: String]
    ) -> APIVehicleCandidate {
        let make = Self.cleaned(values["Make"])
        let model = Self.cleaned(values["Model"])
        let series = Self.cleaned(values["Series"])
        let year = String(request.modelYear)

        // vPIC sometimes returns the badge model in Series and the model family in Model.
        let badge: String?
        if let make, DiagnosticProfileRegistry.normalized(make) == DiagnosticProfileRegistry.normalized(vehicles.makeName),
           let model, let family = vehicles.canonicalSeries(model) {
            badge = series.flatMap { vehicles.canonicalVariant($0, series: family, year: year) }
        } else {
            badge = model
        }

        func text(_ key: String) -> APIVehicleAttribute<String> {
            attribute(Self.cleaned(values[key]))
        }

        func attribute<T: Codable & Equatable & Sendable>(_ value: T?) -> APIVehicleAttribute<T> {
            APIVehicleAttribute(
                value: value, source: values.isEmpty ? .user : .vinDecoder, requiresConfirmation: value == nil
            )
        }

        let displacement = Self.cleaned(values["DisplacementL"]).flatMap(Double.init)
        return APIVehicleCandidate(
            vin: .init(value: vin, source: request.vinSource ?? .user, requiresConfirmation: false),
            modelYear: .init(value: request.modelYear, source: .user, requiresConfirmation: false),
            make: attribute(make),
            model: attribute(badge),
            series: attribute(series),
            vehicleType: text("VehicleType"),
            bodyClass: text("BodyClass"),
            engineModel: text("EngineModel"),
            engineConfiguration: text("EngineConfiguration"),
            displacementL: attribute(displacement.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }),
            engineCylinders: attribute(Self.cleaned(values["EngineCylinders"]).flatMap(Int.init)),
            fuelTypePrimary: text("FuelTypePrimary"),
            fuelTypeSecondary: text("FuelTypeSecondary"),
            driveType: text("DriveType"),
            transmissionStyle: text("TransmissionStyle"),
            manufacturer: text("Manufacturer"),
            plantCountry: text("PlantCountry")
        )
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !["", "NULL", "N/A", "NOT APPLICABLE"].contains(value.uppercased()) else { return nil }
        return value
    }

    private enum IdentificationError: LocalizedError {
        case invalidInput

        var errorDescription: String? {
            "Confirm a valid 17-character VIN and model year."
        }
    }
}

nonisolated struct VPICVehicleLookup: VehicleVINLookup {
    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            config.timeoutIntervalForRequest = 8
            config.timeoutIntervalForResource = 12
            self.session = URLSession(configuration: config)
        }
    }

    func lookup(vin: String, year: Int) async throws -> [String: String] {
        let base = URL(string: "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValuesExtended")!
        var components = URLComponents(url: base.appendingPathComponent(vin), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "modelyear", value: String(year))
        ]
        guard let url = components?.url else { throw LookupError.invalidResponse }
        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode),
              let result = try JSONDecoder().decode(Response.self, from: data).results.first else {
            throw LookupError.invalidResponse
        }
        return result.compactMapValues(\.text)
    }

    private enum LookupError: Error {
        case invalidResponse
    }

    private struct Response: Decodable {
        let results: [[String: Value]]
        private enum CodingKeys: String, CodingKey { case results = "Results" }
    }

    private struct Value: Decodable {
        let text: String?

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self) {
                text = string
            } else if let integer = try? container.decode(Int.self) {
                text = String(integer)
            } else if let number = try? container.decode(Double.self) {
                text = String(number)
            } else {
                text = nil
            }
        }
    }
}
