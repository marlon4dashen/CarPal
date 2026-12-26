import SwiftUI

struct GarageWeatherView: View {
    let simulated: Bool
    @StateObject private var weather = GarageWeather()
    @State private var sheet: WeatherSheet?
    @State private var visible = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL

    enum WeatherSheet: String, Identifiable {
        case consent, settings, manage
        var id: String { rawValue }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { conditions; Spacer(minLength: 0); attribution }
            VStack(alignment: .leading, spacing: 4) { conditions; attribution }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            visible = true
            weather.update(active: phase == .active, simulated: simulated)
        }
        .onDisappear {
            visible = false
            weather.update(active: false, simulated: simulated)
        }
        .onChange(of: phase) { _, value in weather.update(active: visible && value == .active, simulated: simulated) }
        .onChange(of: simulated) { _, value in weather.update(active: visible && phase == .active, simulated: value) }
        .sheet(item: $sheet) { selection in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(title(for: selection)).font(.title2.bold())
                    Text(detail(for: selection)).fixedSize(horizontal: false, vertical: true)
                    switch selection {
                    case .consent:
                        Button { sheet = nil; weather.enable() } label: {
                            Text("Continue").frame(minHeight: 44)
                        }.buttonStyle(.borderedProminent)
                    case .settings:
                        Button {
                            sheet = nil
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            Text("Open Settings").frame(minHeight: 44)
                        }.buttonStyle(.borderedProminent)
                        turnOff
                    case .manage:
                        turnOff
                    }
                    Button { sheet = nil } label: {
                        Text("Cancel").frame(minHeight: 44)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var turnOff: some View {
        Button(role: .destructive) { sheet = nil; weather.disable() } label: {
            Text("Turn off weather").frame(minHeight: 44)
        }
    }

    private var conditions: some View {
        Button {
            switch weather.status {
            case .off: sheet = .consent
            case .denied, .servicesOff, .restricted: sheet = .settings
            case .failed: weather.retry()
            case .ready, .loading: sheet = .manage
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.title3).foregroundStyle(CarPalColor.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(statusTitle).font(.subheadline.weight(.semibold))
                    Text(statusDetail).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("garage.weather")
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var attribution: some View {
        if case .ready = weather.status {
            if simulated {
                Text("Demo weather").font(.caption).foregroundStyle(.secondary)
            } else {
                Link("Open-Meteo ↗", destination: OpenMeteoWeather.licenseURL)
                    .font(.caption)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Open-Meteo, weather data license and attribution")
            }
        } else if case .failed = weather.status {
            Button { weather.disable() } label: {
                Text("Turn off").font(.caption).frame(minWidth: 44, minHeight: 44)
            }
        }
    }

    private var icon: String {
        if case .ready(let reading) = weather.status { return reading.symbol }
        return "cloud.sun"
    }
    private var statusTitle: String {
        switch weather.status {
        case .off: return "Local weather"
        case .loading: return "Checking weather…"
        case .denied: return "Location access is off"
        case .servicesOff: return "Location Services is off"
        case .restricted: return "Location is restricted"
        case .failed: return "Weather unavailable"
        case .ready(let reading): return "\(reading.temperature) °C · \(reading.condition)"
        }
    }
    private var statusDetail: String {
        switch weather.status {
        case .off: return "Set up"
        case .loading: return "Near your phone"
        case .denied, .restricted, .servicesOff: return "Review settings"
        case .failed: return "Retry"
        case .ready(let reading): return "Near your phone · \(reading.observedAt.formatted(date: .abbreviated, time: .shortened))"
        }
    }
    private func title(for selection: WeatherSheet) -> String {
        selection == .settings ? "Weather needs location" : "Local weather"
    }
    private func detail(for selection: WeatherSheet) -> String {
        switch selection {
        case .consent: return simulated ? "Try local weather with sample data. Your location won’t be requested or shared." : "Show weather near your phone while Garage is open. CarPal shares your approximate location with Open-Meteo for a weather estimate."
        case .manage: return simulated ? "These are sample weather conditions." : "Open-Meteo provides estimated weather near your phone. CarPal rounds the temperature and simplifies condition names. Turning weather off won’t change trip tracking."
        case .settings:
            switch weather.status {
            case .servicesOff:
                return "Turn on Location Services in Settings → Privacy & Security to see weather near your phone."
            case .restricted:
                return "Device restrictions may prevent location access. Check your restrictions in Settings."
            default:
                return "Allow location access in Settings to see weather near your phone. You can choose approximate location."
            }
        }
    }
}
