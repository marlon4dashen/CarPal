import Foundation

/// Contains public information licensed under the Open Government Licence – Ontario.
/// The same public file is fetched for everyone. No car or trip data is sent.
actor OntarioFuel {
    static let shared = OntarioFuel()
    nonisolated static let markets = [
        "Ontario Average/Moyenne provinciale", "Toronto East/Est", "Toronto West/Ouest",
        "Ottawa", "Windsor", "London", "Peterborough", "St. Catharine's", "Sudbury",
        "Sault Saint Marie", "Thunder Bay", "North Bay", "Timmins", "Kenora", "Parry Sound"
    ]
    nonisolated static let grades = [
        "Regular Unleaded Gasoline", "Mid-Grade Gasoline", "Premium Gasoline", "Diesel"
    ]
    private var pending: Task<Data, Error>?
    private var retryAfter = Date.distantPast
    private var memory: (data: Data, date: Date)?

    func prices(market: String, grade: String) async throws -> [FuelPrice] {
        #if DEBUG
        if Set(["-simulate019D", "-temporaryHistory", "-useMockAdapter"]).isSubset(of: ProcessInfo.processInfo.arguments) {
            guard market == Self.markets[2], grade == Self.grades[2] else { return [] }
            return [FuelPrice(effective: Date.now.addingTimeInterval(-86400), cadPerLitre: 1.70)]
        }
        #endif
        let data = try await survey()
        return try Self.parse(data, market: market, grade: grade)
    }

    private func survey() async throws -> Data {
        if let pending { return try await pending.value }
        let cache = URL.cachesDirectory.appending(path: "ontario-fuel-v1.csv")
        if memory == nil,
           let saved = try? cache.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
           let data = try? Data(contentsOf: cache) {
            memory = (data, saved)
        }
        if let memory, (0..<86400).contains(Date.now.timeIntervalSince(memory.date)) {
            return memory.data
        }
        if Date.now < retryAfter {
            if let memory { return memory.data }
            throw URLError(.resourceUnavailable)
        }
        let fallback = memory?.data
        let task = Task<Data, Error> {
            do {
                let url = URL(string: "https://ontario.ca/v1/files/fuel-prices/fueltypesall.csv")!
                let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      data.count < 10_000_000,
                      try Self.parse(data, market: Self.markets[0], grade: Self.grades[0]).count > 1
                else { throw URLError(.badServerResponse) }
                try? data.write(to: cache, options: .atomic)
                memory = (data, Date.now)
                return data
            } catch {
                retryAfter = Date.now.addingTimeInterval(900)
                if let fallback { return fallback }
                throw error
            }
        }
        pending = task
        defer { pending = nil }
        return try await task.value
    }

    nonisolated static func parse(_ data: Data, market: String, grade: String, now: Date = .now) throws -> [FuelPrice] {
        guard markets.contains(market), grades.contains(grade) else { throw URLError(.badURL) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        let cutoff = calendar.date(byAdding: .year, value: -2, to: calendar.startOfDay(for: now))!
        let year = String(calendar.component(.year, from: cutoff))
        // Survey fields are comma-delimited, with bilingual headers and trailing empty columns.
        let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: { $0.isNewline })
        guard let header = lines.first else { throw URLError(.cannotParseResponse) }
        let columns = header.split(separator: ",", omittingEmptySubsequences: false)
        guard columns.first == "Date", let index = columns.firstIndex(of: Substring(market)),
              let type = columns.firstIndex(of: "Fuel Type") else { throw URLError(.cannotParseResponse) }
        var prices = [Date: Double]()
        for line in lines.dropFirst() where line.prefix(4) >= year && line.contains(grade) {
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            guard fields.count > max(index, type), fields[type] == grade,
                  let cents = Double(fields[index]), cents.isFinite, cents > 0 else { continue }
            let parts = fields[0].split(separator: "-")
            guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
                  (1...9999).contains(y), (1...12).contains(m), (1...31).contains(d),
                  let day = calendar.date(from: DateComponents(year: y, month: m, day: d)),
                  calendar.component(.day, from: day) == d, day >= cutoff, day <= now else { continue }
            prices[day] = cents / 100
        }
        guard !prices.isEmpty else { throw URLError(.cannotParseResponse) }
        return prices.map { FuelPrice(effective: $0.key, cadPerLitre: $0.value) }.sorted { $0.effective < $1.effective }
    }
}
