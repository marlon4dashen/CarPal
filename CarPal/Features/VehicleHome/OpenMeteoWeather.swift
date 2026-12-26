import Foundation

// Current conditions are weather model estimates. The provider timestamp is preserved.
// https://open-meteo.com/en/docs
// https://open-meteo.com/en/license
struct OpenMeteoWeather {
    static let licenseURL = URL(string: "https://open-meteo.com/en/license")!

    private struct Response: Decodable {
        struct Current: Decodable {
            let time: TimeInterval
            let temperature_2m: Double
            let weather_code: Int
            let is_day: Int
        }
        let current: Current
    }

    static func reading(latitude: Double, longitude: Double) async throws -> GarageWeatherReading {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.open-meteo.com"
        components.path = "/v1/forecast"
        components.queryItems = [
            .init(name: "latitude", value: String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), latitude)),
            .init(name: "longitude", value: String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), longitude)),
            .init(name: "current", value: "temperature_2m,weather_code,is_day"),
            .init(name: "temperature_unit", value: "celsius"),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "forecast_days", value: "1")
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpShouldSetCookies = false
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try decode(data)
    }

    static func decode(_ data: Data, now: Date = .now) throws -> GarageWeatherReading {
        let value = try JSONDecoder().decode(Response.self, from: data).current
        let date = Date(timeIntervalSince1970: value.time)
        guard value.temperature_2m.isFinite, (-100...80).contains(value.temperature_2m),
              date >= now.addingTimeInterval(-60 * 60), date <= now.addingTimeInterval(60 * 15),
              let weather = condition(value.weather_code, daylight: value.is_day == 1) else {
            throw URLError(.cannotParseResponse)
        }
        return .init(temperature: Int(value.temperature_2m.rounded()), condition: weather.0, symbol: weather.1, observedAt: date)
    }

    private static func condition(_ code: Int, daylight: Bool) -> (String, String)? {
        switch code {
        case 0: return ("Clear", daylight ? "sun.max.fill" : "moon.stars.fill")
        case 1: return ("Mostly clear", daylight ? "cloud.sun.fill" : "cloud.moon.fill")
        case 2: return ("Partly cloudy", daylight ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: return ("Cloudy", "cloud.fill")
        case 45, 48: return ("Fog", "cloud.fog.fill")
        case 51, 53, 55: return ("Drizzle", "cloud.drizzle.fill")
        case 56, 57: return ("Freezing drizzle", "cloud.sleet.fill")
        case 61, 63, 65, 80, 81, 82: return ("Rain", "cloud.rain.fill")
        case 66, 67: return ("Freezing rain", "cloud.sleet.fill")
        case 71, 73, 75, 77, 85, 86: return ("Snow", "cloud.snow.fill")
        case 95: return ("Thunderstorms", "cloud.bolt.rain.fill")
        case 96, 99: return ("Thunderstorms with hail", "cloud.bolt.rain.fill")
        default: return nil
        }
    }
}
