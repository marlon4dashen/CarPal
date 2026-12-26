import Foundation
import Testing
@testable import CarPal

struct OpenMeteoWeatherTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func response(time: TimeInterval = 1_699_999_900, temperature: Double = 18.2,
                          code: Int = 2, daylight: Int = 1) -> Data {
        Data("""
        {"current":{"time":\(time),"temperature_2m":\(temperature),"weather_code":\(code),"is_day":\(daylight)}}
        """.utf8)
    }

    @Test func currentWeatherKeepsProviderTimeAndUnits() throws {
        let reading = try OpenMeteoWeather.decode(response(), now: now)
        #expect(reading.temperature == 18)
        #expect(reading.condition == "Partly cloudy")
        #expect(reading.symbol == "cloud.sun.fill")
        #expect(reading.observedAt == Date(timeIntervalSince1970: 1_699_999_900))
        let freezing = try OpenMeteoWeather.decode(response(temperature: -2, code: 66), now: now)
        #expect(freezing.temperature == -2)
        #expect(freezing.condition == "Freezing rain")
        let night = try OpenMeteoWeather.decode(response(code: 0, daylight: 0), now: now)
        #expect(night.symbol == "moon.stars.fill")
    }

    @Test func rejectsStaleFutureUnknownAndMalformedResponses() {
        for data in [response(time: now.timeIntervalSince1970 - 3601),
                     response(time: now.timeIntervalSince1970 + 901),
                     response(temperature: 400), response(code: 100), Data("{}".utf8)] {
            #expect(throws: (any Error).self) { try OpenMeteoWeather.decode(data, now: now) }
        }
    }
}
