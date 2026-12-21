import SwiftData
import SwiftUI

extension DriveBaseline {
    static func load(_ trip: Trip, days: Int, in context: ModelContext) async throws -> Self {
        var result = Self(trip: trip, days: days)
        guard !result.comparisons.isEmpty else { return result }
        let vehicle = trip.vehicleID
        let demo = trip.simulated
        let end = trip.start
        let start = end.addingTimeInterval(-Double(days) * 86400)
        var query = FetchDescriptor<TripRecord>(predicate: #Predicate {
            $0.vehicleID == vehicle && $0.simulated == demo && $0.finished &&
            $0.start >= start && $0.start < end
        })
        query.includePendingChanges = false
        // Decode one report at a time. Only per-drive summaries survive this pass.
        let records = try context.fetch(query, batchSize: 8)
        for record in records {
            await Task.yield()
            try Task.checkCancellation()
            if let prior = record.trip, prior.id == record.id {
                result.include(prior)
            }
        }
        return result
    }
}

struct DriveComparisonView: View {
    let trip: Trip
    @Environment(\.modelContext) private var context
    @State private var expanded = false
    @State private var days = 30
    @State private var baseline: DriveBaseline?
    @State private var failed = false

    var body: some View {
        CarPalCard {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("Earlier drives", selection: $days) {
                        ForEach([7, 30, 90, 365], id: \.self) { day in
                            Text("\(day)d").tag(day).accessibilityLabel("\(day) days")
                        }
                    }.pickerStyle(.segmented)
                    if let baseline, !baseline.comparisons.isEmpty {
                        if let band = baseline.context {
                            Text(band).font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(baseline.comparisons, id: \.key) { item in
                            Divider()
                            comparison(item, showCount: baseline.comparisons.contains { $0.count > 0 })
                        }
                        HStack {
                            Text("A difference alone doesn’t indicate a fault.").font(.footnote)
                            Spacer()
                            CarPalInfo(title: "How drives are compared", message: "Your usual value comes from at least three similar drives. Each drive contributes one typical reading. Drives with too little data are skipped.")
                        }
                    } else if failed {
                        Text("Couldn’t load earlier drives. Reopen the report to try again.")
                    } else if baseline != nil {
                        Text("There weren’t enough readings in similar driving conditions to compare this trip.")
                    } else {
                        ProgressView()
                    }
                }.padding(.top, 12)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Label("Compare drives", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)
                    Text(summary).font(.subheadline).foregroundStyle(CarPalColor.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityIdentifier("baseline.open")
            }
        }
        .task(id: days) {
            baseline = nil
            failed = false
            do {
                let result = try await DriveBaseline.load(trip, days: days, in: context)
                try Task.checkCancellation()
                baseline = result
            } catch is CancellationError {
                return
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private var summary: String {
        if failed { return "History unavailable" }
        guard let baseline else { return "Checking earlier drives…" }
        let items = baseline.comparisons
        guard let item = items.first(where: { $0.usual != nil }) ?? items.first else { return "Too few comparable readings" }
        guard let usual = item.usual else {
            let best = items.map(\.count).max() ?? 0
            return "Building your baseline · \(best) of 3 similar drives in \(days) days"
        }
        let current = value(item.current, item.key)
        let typical = value(usual, item.key)
        let label = item.key == "coolantTemperature" ? "Typical coolant temperature" : name(item.key)
        let comparison = current == typical ? "matches the past \(days) days" : "usual \(typical) over \(days) days"
        let high = item.key == "coolantTemperature" && (trip.stats["coolantTemperature"]?.peak ?? 0) >= 110
        let note = high ? " A high reading was also recorded." : ""
        return "\(label) · \(current) (\(comparison)).\(note)"
    }

    private func comparison(_ item: DriveBaseline.Comparison, showCount: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name(item.key)).font(.subheadline.bold())
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { readings(item) }
                VStack(alignment: .leading) { readings(item) }
            }.font(.subheadline.monospacedDigit())
            if showCount {
                Text("\(item.count) similar earlier \(item.count == 1 ? "drive" : "drives")")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.accessibilityElement(children: .combine)
    }

    @ViewBuilder private func readings(_ item: DriveBaseline.Comparison) -> some View {
        Text("This trip  \(value(item.current, item.key))").foregroundStyle(CarPalColor.accent)
        if let usual = item.usual { Text("Usual  \(value(usual, item.key))") }
        else { Text("Learning").foregroundStyle(.secondary) }
    }

    private func name(_ key: String) -> String {
        switch key {
        case "coolantTemperature": "Coolant temperature"
        case "controlModuleVoltage": "Running voltage"
        case "engineLoad": "Engine load"
        case "shortTermFuelTrim": "Short-term fuel adjustment"
        default: "Long-term fuel adjustment"
        }
    }

    private func value(_ number: Double, _ key: String) -> String {
        let unit = key == "coolantTemperature" ? " °C" : key == "controlModuleVoltage" ? " V" : "%"
        return number.formatted(.number.precision(.fractionLength(1))) + unit
    }
}
