import SwiftUI

private struct Pricing: Codable {
    var manual: [FuelPrice] = []
    var automatic = true
    var market = OntarioFuel.markets[0]
    var grade = OntarioFuel.grades[0]

    var label: String {
        let area = market.components(separatedBy: "/").first ?? market
        return area + " · " + grade.replacingOccurrences(of: " Gasoline", with: "")
    }
}

private struct PriceLookup: Equatable {
    let market: String
    let grade: String
    let automatic: Bool
    let date: Date

    init(_ pricing: Pricing, date: Date) {
        market = pricing.market
        grade = pricing.grade
        automatic = pricing.automatic
        self.date = date
    }
}

private struct PriceQuote: View {
    let prices: [FuelPrice]
    let date: Date

    var body: some View {
        if let price = prices.filter({ $0.effective <= date && date.timeIntervalSince($0.effective) <= 8 * 86400 })
            .max(by: { $0.effective < $1.effective }) {
            let amount = price.cadPerLitre.formatted(.currency(code: "CAD").precision(.fractionLength(3)))
            Text("\(amount)/L · Survey \(price.effective.formatted(Date.FormatStyle(date: .abbreviated, timeZone: TimeZone(identifier: "America/Toronto")!)))")
        } else {
            Text("No recent survey for this drive. You can enter your own price.")
        }
    }
}

struct FuelCard: View {
    let summary: FuelSummary
    let weekly: Bool
    @AppStorage private var saved: Data
    @State private var editing = false

    static func key(_ id: UUID, _ simulated: Bool) -> String {
        "fuel.price.\(simulated ? "demo" : "vehicle").\(id)"
    }

    init(summary: FuelSummary, vehicle: UUID, simulated: Bool, weekly: Bool = false) {
        self.summary = summary
        self.weekly = weekly
        _saved = AppStorage(wrappedValue: Data(), Self.key(vehicle, simulated))
    }

    @State private var regional: [FuelPrice] = []
    @State private var resolved: PriceLookup?
    private var settings: Pricing? { try? JSONDecoder().decode(Pricing.self, from: saved) }
    private var request: PriceLookup? {
        guard let settings, settings.automatic, let first = summary.firstFuelDate else { return nil }
        return PriceLookup(settings, date: first)
    }
    private var amount: Double? {
        guard let settings else { return nil }
        if settings.automatic {
            return resolved == request ? summary.cost(prices: regional, regional: true) : nil
        }
        return summary.cost(prices: settings.manual)
    }

    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 12) {
                if weekly {
                    Label("This week", systemImage: "calendar").font(.title3.bold())
                    Text((Calendar.current.isDateInToday(summary.start) ? "Today" : summary.start.formatted(.dateTime.month().day()) + " – Today") + " · " +
                         (summary.count == 1 ? "1 drive" : "\(summary.count) drives"))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if summary.count == 0 {
                    Text("Finished drives with car readings will appear here.")
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 18) { metrics }
                            .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 10) { metrics }
                    }
                    if summary.distancePartial && summary.km != nil {
                        Text("Distance covers recorded sections only.").font(.caption)
                    }
                    if let first = summary.firstFuelDate {
                        if summary.partial {
                            Label(coverage,
                                  systemImage: "clock.badge.exclamationmark")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        DisclosureGroup("Fuel details") {
                            VStack(alignment: .leading, spacing: 8) {
                                if let rate = summary.per100 {
                                    Text("≈ \(rate.formatted(.number.precision(.fractionLength(1)))) L/100 km")
                                }
                                Text("Estimates cover only sections with both speed and fuel readings.")
                                if let settings, settings.automatic {
                                    Text(settings.label)
                                    if resolved == request {
                                        if !weekly || summary.fuelCount == 1 {
                                            PriceQuote(prices: regional, date: first)
                                        }
                                        Text("Each drive uses the latest Ontario survey on or before its date, up to eight days earlier. Your actual price may differ.")
                                    }
                                    surveyLink
                                } else if settings != nil {
                                    Text("Cost uses the price you saved for each drive.")
                                }
                                if weekly {
                                    Text("Includes this car’s drives, even if unconfirmed. Passenger and transit trips are excluded.")
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                        }.font(.subheadline)
                        if request != nil {
                            if resolved != request {
                                ProgressView("Checking regional prices…")
                            } else if amount == nil {
                                Text("Regional price unavailable for some readings. Try again later or enter a price.").font(.caption)
                            }
                        }
                        Button(settings == nil ? "Set fuel price" : "Edit fuel price") {
                            editing = true
                        }.accessibilityIdentifier("fuel.price")
                        .sheet(isPresented: $editing) {
                            FuelPriceEditor(settings: settings ?? Pricing(), first: first) { updated in
                                saved = try JSONEncoder().encode(updated)
                            }
                        }
                    } else {
                        Label("No fuel readings recorded.", systemImage: "fuelpump")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .task(id: request) {
            guard let request else { resolved = nil; return }
            let values = try? await OntarioFuel.shared.prices(market: request.market, grade: request.grade)
            guard !Task.isCancelled else { return }
            regional = values ?? []
            resolved = request
        }
    }

    private var coverage: String {
        let covered = summary.fuelKM.formatted(.number.precision(.fractionLength(2)))
        let note: String
        if let total = summary.km, summary.fuelKM + 0.01 < total, !summary.distancePartial {
            note = "Fuel recorded for \(covered) of \(km(total))."
        } else {
            note = "Partial fuel readings over \(km(summary.fuelKM))."
        }
        guard weekly && summary.fuelCount < summary.count else { return note }
        return note + " \(summary.fuelCount) of \(summary.count) drives included."
    }

    private func km(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2))) + " km"
    }

    @ViewBuilder private var metrics: some View {
        metric("Distance", "road.lanes", summary.km.map { "≈ " + km($0) } ?? "Unavailable")
        if let litres = summary.litres {
            metric("Fuel used", "fuelpump", "≈ " + litres.formatted(.number.precision(.fractionLength(2))) + " L")
            if let amount {
                metric(summary.partial ? "Est. partial cost" : "Est. cost", "dollarsign.circle",
                       amount.formatted(.currency(code: "CAD")))
            }
        }
    }

    private func metric(_ title: String, _ symbol: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(CarPalColor.accent)
        }.accessibilityElement(children: .combine)
    }
}

private var surveyLink: some View {
    Link("Source · Ontario fuel price survey", destination: URL(string: "https://data.ontario.ca/en/dataset/fuels-price-survey-information")!)
}

private struct FuelPriceEditor: View {
    @State private var settings: Pricing
    @State private var preview: [FuelPrice]?
    let first: Date
    private var prices: [FuelPrice] { settings.manual }
    let save: (Pricing) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var date: Date
    @State private var failed = false

    init(settings: Pricing, first: Date, save: @escaping (Pricing) throws -> Void) {
        _settings = State(initialValue: settings)
        self.first = first
        self.save = save
        _date = State(initialValue: settings.manual.contains { $0.effective <= first } ? .now : min(first, .now))
    }

    private var parsed: Double? {
        let value = input.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard value.range(of: "^[0-9]{1,2}([.][0-9]{1,3})?$", options: .regularExpression) != nil,
              let price = Double(value), price > 0 else { return nil }
        return price
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Price source", selection: $settings.automatic) {
                    Text("Regional average").tag(true)
                    Text("My price").tag(false)
                }.pickerStyle(.segmented)
                if settings.automatic {
                    Section {
                        Picker("Market", selection: $settings.market) {
                            ForEach(OntarioFuel.markets, id: \.self) { name in
                                Text(name.components(separatedBy: "/").first ?? name).tag(name)
                            }
                        }
                        Picker("Fuel", selection: $settings.grade) {
                            ForEach(OntarioFuel.grades, id: \.self) { Text($0).tag($0) }
                        }
                    } footer: {
                        Text("Choose once for this car. Each drive uses a weekly price for its date. Your route stays on this phone. Switching sources keeps your saved prices.")
                    }
                    Section("First drive with fuel readings") {
                        if let preview {
                            PriceQuote(prices: preview, date: first)
                        } else {
                            ProgressView("Checking prices…")
                        }
                        surveyLink
                    }.task(id: PriceLookup(settings, date: first)) {
                        preview = nil
                        let result = try? await OntarioFuel.shared.prices(market: settings.market, grade: settings.grade)
                        if !Task.isCancelled { preview = result ?? [] }
                    }
                } else {
                    Section {
                        TextField("CAD per litre", text: $input).keyboardType(.decimalPad)
                            .accessibilityIdentifier("fuel.amount")
                        DatePicker("Starting", selection: $date, in: ...Date.now, displayedComponents: .date)
                    } footer: {
                        Text("Enter dollars per litre, such as 1.659. This replaces any price on that date and applies until the next saved price.")
                    }
                    if failed { Text("Couldn’t save this price. Try again.") }
                    if !prices.isEmpty {
                        Section("Saved prices") {
                            ForEach(prices.sorted { $0.effective > $1.effective }, id: \.effective) { item in
                                Button {
                                    date = item.effective
                                    input = item.cadPerLitre.formatted(.number.precision(.fractionLength(3)))
                                } label: {
                                    Text(item.effective.formatted(date: .abbreviated, time: .omitted) +
                                         " · " + item.cadPerLitre.formatted(.currency(code: "CAD").precision(.fractionLength(3))))
                                }
                            }
                        }
                    }
                }
            }.navigationTitle("Fuel price").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if settings.automatic {
                            do { try save(settings); dismiss() } catch { failed = true }
                            return
                        }
                        guard let parsed else { return }
                        let day = Calendar.current.startOfDay(for: date)
                        let updated = prices.filter { !Calendar.current.isDate($0.effective, inSameDayAs: day) }
                        do {
                            settings.manual = updated + [FuelPrice(effective: day, cadPerLitre: parsed)]
                            try save(settings)
                            dismiss()
                        } catch { failed = true }
                    }.disabled(!settings.automatic && parsed == nil)
                }
            }
        }
    }
}
