import SwiftUI

struct HistoryFacts {
    let role: TravelRole
    let minutes: Double
    let km: Double?

    init(_ trip: Trip) {
        role = trip.role ?? .unknown
        minutes = trip.duration / 60
        let distance = trip.estimatedDistance
        km = trip.average != nil && distance.isFinite && distance >= 0 ? distance : nil
    }
}

struct HistoryFilters: Equatable {
    struct Bounds: Equatable {
        var from = ""
        var to = ""
        var active: Bool { !from.isEmpty || !to.isEmpty }

        func summary(_ unit: String) -> String? {
            guard active else { return nil }
            if from.isEmpty { return "≤ \(to) \(unit)" }
            if to.isEmpty { return "≥ \(from) \(unit)" }
            return "\(from)–\(to) \(unit)"
        }

        private func parse(_ value: String) -> Double? {
            let text = value.replacingOccurrences(of: ",", with: ".")
            guard text.allSatisfy({ $0.isNumber || $0 == "." }),
                  let number = Double(text), number.isFinite else { return nil }
            return number
        }
        var range: ClosedRange<Double>? {
            guard let lower = from.isEmpty ? 0 : parse(from),
                  let upper = to.isEmpty ? Double.greatestFiniteMagnitude : parse(to),
                  lower <= upper else { return nil }
            return lower...upper
        }
    }
    var role: TravelRole?
    var duration = Bounds()
    var distance = Bounds()
    var count: Int { [role != nil, duration.active, distance.active].filter { $0 }.count }
    var summary: String {
        [role?.rawValue, duration.summary("min"), distance.summary("km")].compactMap { $0 }.joined(separator: " · ")
    }
    var valid: Bool { duration.range != nil && distance.range != nil }

    func matches(_ facts: HistoryFacts) -> Bool {
        if let role, role != facts.role { return false }
        if duration.active && duration.range?.contains(facts.minutes) != true { return false }
        if distance.active {
            guard let km = facts.km, distance.range?.contains(km) == true else { return false }
        }
        return true
    }
}

struct HistoryFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: HistoryFilters
    let records: [HistoryFacts]
    let apply: (HistoryFilters) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Picker("Travel type", selection: $draft.role) {
                    Text("All").tag(nil as TravelRole?)
                    ForEach(TravelRole.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
                }.accessibilityIdentifier("history.role")
                bounds("Duration (min)", $draft.duration)
                bounds("Distance (km)", $draft.distance)
                Section {
                    let count = records.filter(draft.matches).count
                    Button {
                        apply(draft)
                        dismiss()
                    } label: {
                        Text(count == 1 ? "Show 1 trip" : "Show \(count) trips")
                            .foregroundStyle(CarPalColor.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.borderedProminent).disabled(!draft.valid)
                        .accessibilityIdentifier("history.apply")
                } footer: {
                    Text("Trips must match all filters. Both limits are included. A distance filter skips trips with no distance.")
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Filters").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Clear") { draft = HistoryFilters() } }
            }
        }
    }

    private func bounds(_ name: String, _ values: Binding<HistoryFilters.Bounds>) -> some View {
        Section {
            HStack {
                TextField("From", text: values.from).accessibilityLabel(name + " from")
                Divider()
                TextField("To", text: values.to).accessibilityLabel(name + " to")
            }.keyboardType(.decimalPad)
        } header: {
            Text(name)
        } footer: {
            if values.wrappedValue.range == nil {
                Text("Use positive numbers or zero. The first limit can’t exceed the second.").foregroundStyle(CarPalColor.warning)
            }
        }
    }
}
