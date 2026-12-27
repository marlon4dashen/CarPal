import SwiftUI

private struct Pricing: Codable {
    var manual: [FuelPrice] = []
    var automatic = true
    var market = OntarioFuel.markets[0]
    var grade = ""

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
    let trip: Trip?
    private var gasoline: Bool { summary.gasoline }
    private var regionalGrades: [String] { OntarioFuel.grades.filter { summary.supportsRegionalGrade($0) } }

    #if DEBUG
    static func seedPrice(_ id: UUID, start: Date, priced: Bool) {
        seedPrices(id, prices: priced ? [FuelPrice(effective: start, cadPerLitre: 1.70)] : [])
    }

    static func seedPrices(_ id: UUID, prices: [FuelPrice]) {
        let pricing = Pricing(manual: prices, automatic: false)
        let data = prices.isEmpty ? nil : try? JSONEncoder().encode(pricing)
        UserDefaults.standard.set(data, forKey: key(id, true))
    }
    #endif
    @AppStorage private var saved: Data
    @State private var editing = false

    static func key(_ id: UUID, _ simulated: Bool) -> String {
        "fuel.price.\(simulated ? "demo" : "vehicle").\(id)"
    }

    init(summary: FuelSummary, vehicle: UUID, simulated: Bool, weekly: Bool = false, trip: Trip? = nil) {
        self.trip = trip
        self.summary = summary
        self.weekly = weekly
        _saved = AppStorage(wrappedValue: Data(), Self.key(vehicle, simulated))
    }

    @State private var regional: [FuelPrice] = []
    @State private var resolved: PriceLookup?
    private var storedSettings: Pricing? { try? JSONDecoder().decode(Pricing.self, from: saved) }
    private var settings: Pricing? {
        guard let settings = storedSettings,
              !settings.automatic || regionalGrades.contains(settings.grade) else { return nil }
        return settings
    }

    private var estimateTitle: String {
        if summary.provisional {
            return summary.partial ? "Partial provisional estimate" : "Provisional estimate"
        }
        return summary.partial ? "Partial fuel estimate" : "Fuel estimate"
    }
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

    private var tripPrice: FuelPrice? {
        guard let settings, amount != nil else { return nil }
        return summary.appliedManualPrice(settings.automatic ? regional : settings.manual)
    }

    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 12) {
                if weekly {
                    HStack {
                        Label("This week", systemImage: "calendar").font(.title3.bold())
                        Spacer()
                        if summary.firstFuelDate != nil {
                            CarPalInfo(title: "About this estimate", message: weeklyHelp)
                        }
                    }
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
                        Text("Partial distance").font(.caption)
                    }
                    if let first = summary.firstFuelDate {
                        if weekly {
                            if summary.partial {
                                Text("Partial estimate · Some fuel readings are missing.")
                                    .font(.footnote.weight(.medium)).foregroundStyle(CarPalColor.warning)
                            }
                            if summary.provisional {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(summary.direct ? "Includes provisional estimates" : "Provisional estimate").fontWeight(.semibold)
                                    Text("Fuel use and cost may be inaccurate.")
                                }.font(.footnote).foregroundStyle(CarPalColor.warning)
                            }
                        } else {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    if let rate = summary.per100 {
                                        Text("≈ \(rate.formatted(.number.precision(.fractionLength(1)))) L/100 km")
                                    }
                                    if summary.partial || summary.provisional {
                                        Text(estimateTitle).foregroundStyle(CarPalColor.warning)
                                    }
                                    if let settings, settings.automatic {
                                        Text(settings.label).font(.caption)
                                        if let quote = tripPrice {
                                            Text("Survey · " + quote.effective.formatted(Date.FormatStyle(date: .abbreviated, timeZone: TimeZone(identifier: "America/Toronto")!))).font(.caption)
                                        }
                                        surveyLink.font(.caption)
                                    } else if settings != nil && amount == nil {
                                        Text("No saved price applies to this drive.").font(.caption)
                                    }
                                }.font(.subheadline)
                                Spacer()
                                CarPalInfo(title: "About this estimate", message: "Only sections with both speed and fuel readings count. " + (settings?.automatic == true ? "The Ontario survey can be up to eight days older than this drive. Your price may differ." : "Cost uses the fuel price that applies on the drive date."))
                            }
                            if summary.provisional {
                                Text("Fuel use and cost may be inaccurate.").font(.footnote)
                            }
                            if summary.partial { Text(coverage).font(.footnote.weight(.medium)) }
                        }
                        if weekly && amount == nil && (request == nil || resolved == request) {
                            Text("Cost unavailable. A drive is missing a fuel price.")
                                .font(.footnote.weight(.medium)).foregroundStyle(CarPalColor.warning)
                        }
                        if weekly && (summary.per100 != nil || settings != nil) {
                            DisclosureGroup("Fuel details") {
                                VStack(alignment: .leading, spacing: 8) {
                                    if let rate = summary.per100 {
                                        Text("≈ \(rate.formatted(.number.precision(.fractionLength(1)))) L/100 km")
                                    }
                                    if let settings, settings.automatic {
                                        Text(settings.label)
                                        if resolved == request {
                                            if summary.fuelCount == 1 {
                                                PriceQuote(prices: regional, date: first)
                                            }
                                            Text("Each drive uses the latest Ontario survey on or before its date, up to eight days earlier. Your actual price may differ.")
                                        }
                                        surveyLink
                                    } else if settings != nil {
                                        Text(amount == nil ? "No saved price applies to one or more drives." : "Cost uses the price you saved for each drive.")
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                            }.font(.subheadline)
                        }
                        if request != nil {
                            if resolved != request {
                                ProgressView("Checking regional prices…")
                            } else if amount == nil && !weekly {
                                Text("Regional price unavailable for some readings. Try again later or enter a price.").font(.caption)
                            }
                        }
                        Button { editing = true } label: {
                            if weekly {
                                Text(settings == nil ? "Set fuel price" : "Edit fuel price")
                            } else {
                                HStack {
                                    Text("Fuel price")
                                    Spacer()
                                    if let quote = tripPrice {
                                        Text(quote.cadPerLitre.formatted(.currency(code: "CAD").precision(.fractionLength(3))) + "/L")
                                    } else if request == nil || resolved == request {
                                        Text(settings == nil ? "Set price" : "Edit price")
                                    }
                                    Image(systemName: "chevron.right").font(.caption)
                                }.font(.subheadline).frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }.accessibilityIdentifier("fuel.price")
                        .sheet(isPresented: $editing) {
                            FuelPriceEditor(settings: storedSettings, first: first, gasoline: gasoline, regionalGrades: regionalGrades) { updated in
                                saved = try JSONEncoder().encode(updated)
                            }
                        }
                    } else {
                        Label(summary.missingFuel, systemImage: "fuelpump")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if !weekly, let trip, let evidence = trip.evidence {
                        Divider()
                        DisclosureGroup {
                            TripEfficiency(trip: trip, evidence: evidence, summary: summary, cost: amount)
                        } label: {
                            Label("Trip details", systemImage: "chart.pie").font(.subheadline.bold()).frame(minHeight: 44)
                        }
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
        if let trip, trip.fuel != nil || trip.lastTank != nil || trip.reportedFuelType != nil || trip.attemptedFlow == true {
            FuelReadingsCard(trip: trip, provisional: summary.provisional)
        }
    }

    private var weeklyHelp: String {
        "This week includes finished drives with car readings, even if unconfirmed. Passenger and transit trips don’t count. Only sections with both speed and fuel readings count. " +
        (summary.partial ? coverage + " " : "") +
        "Each drive uses the latest applicable price on or before its date. Regional prices can be up to eight days old."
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

    let gasoline: Bool
    let regionalGrades: [String]

    init(settings: Pricing?, first: Date, gasoline: Bool, regionalGrades: [String], save: @escaping (Pricing) throws -> Void) {
        self.gasoline = gasoline
        self.regionalGrades = regionalGrades
        var settings = settings ?? Pricing(grade: gasoline ? "" : regionalGrades.first ?? "")
        if !regionalGrades.contains(settings.grade) {
            settings.grade = ""
        }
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
                            if settings.grade.isEmpty { Text("Choose grade").tag("") }
                            ForEach(regionalGrades, id: \.self) { Text($0).tag($0) }
                        }
                    } footer: {
                        Text((gasoline ? "Choose the gasoline grade you used. " : "") + "Choose once for this car. Each drive uses a weekly price for its date. Your route stays on this phone. Switching sources keeps your saved prices.")
                    }
                    Section("First drive with fuel readings") {
                        if settings.grade.isEmpty {
                            Text(regionalGrades.isEmpty ? "No compatible regional price is available. You can enter your own price." : "Choose a fuel grade to check prices.")
                        } else if let preview {
                            PriceQuote(prices: preview, date: first)
                        } else {
                            ProgressView("Checking prices…")
                        }
                        surveyLink
                    }.task(id: PriceLookup(settings, date: first)) {
                        preview = nil
                        guard !settings.grade.isEmpty else { return }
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
                    }.disabled(settings.automatic ? settings.grade.isEmpty : parsed == nil)
                }
            }
        }
    }
}

private struct FuelReadingsCard: View {
    let trip: Trip
    let provisional: Bool

    private var method: String {
        if provisional {
            return "CarPal uses the car’s 019D fuel flow and assumes 730 grams per litre of gasoline. We haven’t verified this estimate on this car. Tank level alone can’t tell us how much fuel you used."
        }
        return "Tank level alone can’t tell us how much fuel you used. Fuel type doesn’t tell us the grade."
    }

    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Fuel readings").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About fuel readings", message: method)
                }
                if let tank = trip.lastTank {
                    LabeledContent("Last tank level") {
                        Text("\(tank.percent.formatted(.number.precision(.fractionLength(1))))% · \(tank.time.formatted(date: .omitted, time: .shortened))")
                    }
                }
                if let type = trip.reportedFuelType {
                    LabeledContent("Reported fuel type", value: type == 1 ? "Gasoline" : type == 4 ? "Diesel" : "Other")
                }
                DiagnosticExportButton(title: "Export fuel data",
                    caption: "Includes saved fuel, speed, RPM, elapsed time and available airflow readings. No VIN or route.",
                    filename: "CarPal-Fuel") { try TripFuelExport(trip).data() }
                    .accessibilityIdentifier("fuel.export")
            }
        }
    }
}
