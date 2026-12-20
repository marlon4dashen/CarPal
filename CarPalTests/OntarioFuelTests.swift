import Foundation
import Testing
@testable import CarPal

struct OntarioFuelTests {
    @Test func surveyUsesOntarioMidnightAndMatchingGrade() throws {
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-20T18:00:00Z"))
        let csv = [
            "Date,Toronto East/Est,Ottawa,Fuel Type,",
            "2026-12-14,175.6,168.0,Premium Gasoline,",
            "2026-12-14,145.0,138.2,Regular Unleaded Gasoline,",
            "2026-12-07,0,170,Premium Gasoline,",
            "2026-11-30,,170,Premium Gasoline,",
            "2026-12-21,180,175,Premium Gasoline,",
            "2023-11-30,162,164,Premium Gasoline,"
        ].joined(separator: "\r\n")
        let entries = try OntarioFuel.parse(Data(csv.utf8), market: "Toronto East/Est", grade: "Premium Gasoline", now: now)
        #expect(entries.count == 1)
        #expect(entries.first?.effective == ISO8601DateFormatter().date(from: "2026-12-14T05:00:00Z"))
        #expect(abs((entries.first?.cadPerLitre ?? 0) - 1.756) < 0.0001)
        #expect(throws: URLError.self) {
            try OntarioFuel.parse(Data("offline".utf8), market: "Toronto East/Est", grade: "Premium Gasoline", now: now)
        }
    }
}
