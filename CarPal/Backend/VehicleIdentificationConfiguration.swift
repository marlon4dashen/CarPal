enum VehicleIdentificationConfiguration {
    static func client(usesScriptedAdapter: Bool) -> LocalVehicleIdentificationClient {
        LocalVehicleIdentificationClient(provider: usesScriptedAdapter ? nil : VPICVehicleLookup())
    }
}
