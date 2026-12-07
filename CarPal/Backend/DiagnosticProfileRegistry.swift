import Foundation

nonisolated struct DiagnosticProfileRegistry: Sendable {
    private struct Profile: Decodable, Sendable {
        struct Match: Decodable, Sendable {
            let makes: [String]
            let models: [String]
            let years: [Int]
            let engineModels: [String]
            let fuelTypes: [String]
            let markets: [String]
        }

        struct HealthScan: Decodable, Sendable {
            let enabled: Bool
            let collectionPlan: String?
            let ruleSet: String?
        }

        let id: String
        let version: String
        let state: String
        let match: Match
        let healthScan: HealthScan
        let limitations: [String]
    }

    private struct Catalog: Decodable, Sendable {
        let schemaVersion: String
        let supportedAdapters: [String]
        let profiles: [Profile]
    }

    static let bundled = Result { try Self(bundle: .main) }

    private let catalog: Catalog
    private let vehicles: LexusVehicleCatalogRepository

    init(bundle: Bundle, vehicles: LexusVehicleCatalogRepository = .shared) throws {
        guard let url = bundle.url(forResource: "diagnostic_profiles", withExtension: "json", subdirectory: "Resources")
            ?? bundle.url(forResource: "diagnostic_profiles", withExtension: "json") else {
            throw CatalogError.unavailable
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        catalog = try decoder.decode(Catalog.self, from: Data(contentsOf: url))
        guard catalog.schemaVersion == "1", !catalog.supportedAdapters.isEmpty else {
            throw CatalogError.unavailable
        }
        self.vehicles = vehicles
    }

    func resolve(_ request: APIDiagnosticProfileResolveRequest) -> APIDiagnosticEligibility {
        guard Self.contains(request.adapter.model, in: catalog.supportedAdapters) else {
            return ineligible("This adapter model is outside CarPal’s supported setup.")
        }

        let identity = request.identity
        guard let make = identity.make.value,
              let model = identity.model.value,
              let year = identity.modelYear.value else {
            return ineligible("Confirm the vehicle details to check scan compatibility.", quick: .limited)
        }

        let catalogMatches = vehicles.seriesNames.contains { series in
            vehicles.canonicalVariant(model, series: series, year: String(year)) != nil
        }
        guard Self.normalized(make) == Self.normalized(vehicles.makeName), catalogMatches else {
            return ineligible("This vehicle is outside the supported Lexus NX and RX catalog.")
        }

        let quick: APISupportLevel = request.obdIdentity.supportedModes.contains(1) ? .supported : .limited
        let matching = catalog.profiles.filter { profile in
            profile.state == "enabled"
                && Self.contains(make, in: profile.match.makes)
                && Self.contains(model, in: profile.match.models)
                && profile.match.years.contains(year)
                && Self.matches(request.adapter.market, criteria: profile.match.markets)
                && Self.matches(identity.engineModel.value, criteria: profile.match.engineModels)
                && Self.matches(identity.fuelTypePrimary.value, criteria: profile.match.fuelTypes)
                && !identity.make.requiresConfirmation
                && !identity.model.requiresConfirmation
                && !identity.modelYear.requiresConfirmation
                && (profile.match.engineModels.isEmpty || !identity.engineModel.requiresConfirmation)
                && (profile.match.fuelTypes.isEmpty || !identity.fuelTypePrimary.requiresConfirmation)
        }
        guard matching.count == 1, let profile = matching.first else {
            return ineligible(
                matching.isEmpty
                    ? "No enabled Health Scan profile matches the confirmed vehicle and powertrain."
                    : "More than one Health Scan profile matches. Health Scan is unavailable.",
                quick: quick
            )
        }

        let healthSupported = profile.healthScan.enabled && quick == .supported
        return APIDiagnosticEligibility(
            profileID: profile.id,
            profileVersion: profile.version,
            quickScan: quick,
            healthScan: healthSupported ? .supported : .unsupported,
            collectionPlan: healthSupported ? profile.healthScan.collectionPlan : nil,
            ruleSet: healthSupported ? profile.healthScan.ruleSet : nil,
            limitations: profile.limitations + capabilityLimitations(for: quick)
        )
    }

    func containsEnabledProfile(id: String, version: String) -> Bool {
        catalog.profiles.filter { $0.id == id && $0.version == version && $0.state == "enabled" }.count == 1
    }

    private func ineligible(_ reason: String, quick: APISupportLevel = .unsupported) -> APIDiagnosticEligibility {
        APIDiagnosticEligibility(
            profileID: nil, profileVersion: nil, quickScan: quick, healthScan: .unsupported,
            collectionPlan: nil, ruleSet: nil, limitations: [reason] + capabilityLimitations(for: quick)
        )
    }

    private func capabilityLimitations(for quick: APISupportLevel) -> [String] {
        quick == .limited ? ["Scan support requires standard OBD capability discovery."] : []
    }

    private static func matches(_ value: String?, criteria: [String]) -> Bool {
        criteria.isEmpty || value.map { contains($0, in: criteria) } == true
    }

    private static func contains(_ value: String, in options: [String]) -> Bool {
        let target = normalized(value)
        return options.contains { normalized($0) == target }
    }

    static func normalized(_ value: String) -> String {
        value.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private enum CatalogError: LocalizedError {
        case unavailable

        var errorDescription: String? {
            "CarPal could not read its bundled diagnostic profiles."
        }
    }
}
