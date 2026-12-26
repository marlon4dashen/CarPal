import CoreLocation
import SwiftUI

struct GarageWeatherReading {
    let temperature: Int
    let condition: String
    let symbol: String
    let observedAt: Date
}

@MainActor
final class GarageWeather: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum Status {
        case off, loading, denied, restricted, servicesOff, failed, ready(GarageWeatherReading)
    }

    private let manager = CLLocationManager()
    private var lookup: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private var generation = UUID()
    private var active = false
    private var simulated = false
    private var awaitingLocation = false
    private var requestedPermission = false
    private var lastAttempt: Date?
    private var fixtureFailureConsumed = false
    private let defaults = UserDefaults.standard
    private var key: String { simulated ? "garage.weather.demoConsent" : "garage.weather.openMeteoConsent" }
    private var consented: Bool { defaults.bool(forKey: key) }
    @Published private(set) var status: Status = .off

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.delegate = self
    }

    func update(active: Bool, simulated: Bool) {
        if self.simulated != simulated {
            cancel()
            self.simulated = simulated
            lastAttempt = nil
            status = .off
        }
        self.active = active
        guard active else {
            cancel()
            if case .loading = status { status = consented ? .failed : .off }
            return
        }
        refresh()
    }

    func enable() {
        defaults.set(true, forKey: key)
        refresh(force: true)
    }

    func disable() {
        defaults.removeObject(forKey: key)
        cancel()
        lastAttempt = nil
        status = .off
    }

    func retry() { refresh(force: true) }

    private func refresh(force: Bool = false) {
        guard active, consented else { return }
        if !simulated, let blocked = authorizationIssue(), case .restricted = blocked {
            cancel()
            status = blocked
            return
        }
        if !force {
            if case .loading = status { return }
            if case .ready = status, (simulated || authorizationIssue() == nil),
               let lastAttempt, Date().timeIntervalSince(lastAttempt) < 15 * 60 { return }
        }
        cancel()
        lastAttempt = .now
        status = .loading
        if simulated {
            let token = generation
            lookup = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(700))
                guard let self, !Task.isCancelled, self.generation == token else { return }
                if ProcessInfo.processInfo.arguments.contains("-garage-weather-failure"), !self.fixtureFailureConsumed {
                    self.fixtureFailureConsumed = true
                    self.status = .failed
                } else {
                    self.status = .ready(.init(temperature: 18, condition: "Partly cloudy", symbol: "cloud.sun.fill", observedAt: .now))
                }
            }
            return
        }
        let token = generation
        lookup = Task { [weak self] in
            let servicesEnabled = await Task.detached { CLLocationManager.locationServicesEnabled() }.value
            guard let self, !Task.isCancelled, self.generation == token, self.active else { return }
            guard servicesEnabled else { self.status = .servicesOff; return }
            if let blocked = self.authorizationIssue() { self.status = blocked; return }
            if self.manager.authorizationStatus == .notDetermined {
                if !self.requestedPermission {
                    self.requestedPermission = true
                    self.manager.requestWhenInUseAuthorization()
                }
            } else {
                self.requestedPermission = false
                self.requestLocation()
            }
        }
    }

    private func authorizationIssue() -> Status? {
        switch manager.authorizationStatus {
        case .denied: return .denied
        case .restricted: return .restricted
        default: return nil
        }
    }

    private func requestLocation() {
        guard active, consented, !simulated, !awaitingLocation else { return }
        let token = generation
        awaitingLocation = true
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard let self, !Task.isCancelled, self.generation == token else { return }
            self.cancel()
            self.status = .failed
        }
        manager.requestLocation()
    }

    private func cancel() {
        generation = UUID()
        lookup?.cancel()
        lookup = nil
        timeout?.cancel()
        timeout = nil
        awaitingLocation = false
        manager.stopUpdatingLocation()
    }

    private func fetch(_ location: CLLocation) {
        let token = generation
        awaitingLocation = false
        // The provider receives a rounded grid point only, independent of system precision.
        let coordinate = location.coordinate
        let coarse = CLLocation(latitude: (coordinate.latitude * 20).rounded() / 20,
                                longitude: (coordinate.longitude * 20).rounded() / 20)
        lookup = Task { [weak self] in
            do {
                let reading = try await OpenMeteoWeather.reading(latitude: coarse.coordinate.latitude, longitude: coarse.coordinate.longitude)
                guard let self, !Task.isCancelled, self.generation == token, self.active, self.consented else { return }
                self.timeout?.cancel()
                self.status = .ready(reading)
            } catch {
                guard let self, !Task.isCancelled, self.generation == token else { return }
                self.timeout?.cancel()
                self.status = .failed
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard active, consented, !simulated else { return }
            if let blocked = authorizationIssue() {
                cancel()
                status = blocked
            } else if requestedPermission, self.manager.authorizationStatus != .notDetermined {
                requestedPermission = false
                refresh(force: true)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard awaitingLocation, active, consented, !simulated else { return }
            guard let fix = locations.last, fix.horizontalAccuracy >= 0,
                  CLLocationCoordinate2DIsValid(fix.coordinate), abs(fix.timestamp.timeIntervalSinceNow) < 120 else {
                cancel()
                status = .failed
                return
            }
            fetch(fix)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard awaitingLocation, active, consented, !simulated else { return }
            cancel()
            status = authorizationIssue() ?? .failed
        }
    }
}
