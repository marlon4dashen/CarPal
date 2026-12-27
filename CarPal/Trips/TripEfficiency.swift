import SwiftUI
import Charts

private func elapsed(_ value: Double) -> String {
    let seconds = Int(max(0, value.rounded()))
    if seconds < 60 { return "\(seconds) s" }
    return "\(seconds / 60) min" + (seconds % 60 == 0 ? "" : " \(seconds % 60) s")
}

private func volume(_ litres: Double) -> String {
    if litres > 0, litres < 0.005 { return "<0.01 L" }
    return litres.formatted(.number.precision(.fractionLength(2))) + " L"
}

struct TripEfficiency: View {
    let trip: Trip
    let evidence: TripEvidenceSummary
    let summary: FuelSummary
    let cost: Double?
    let editPrice: () -> Void

    private enum Metric: String, CaseIterable { case time = "Time", fuel = "Fuel", cost = "Cost" }
    private struct Slice: Identifiable {
        let id: String
        let value: Double
        let color: Color
    }
    @State private var metric = Metric.cost
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var size
    private var total: Double? {
        switch metric {
        case .time: trip.duration
        case .fuel: summary.litres
        case .cost: cost
        }
    }
    private var price: Double? {
        guard let cost, let litres = summary.litres, litres > 0 else { return nil }
        return cost / litres
    }
    private var idle: Double? {
        guard evidence.idleFuelSeconds > 0 else { return nil }
        if metric == .cost { return price.map { $0 * evidence.idleFuelLitres } }
        return evidence.idleFuelLitres
    }
    private var partial: Bool {
        summary.partial || evidence.idleFuelSeconds + 0.001 < evidence.runningWaitSeconds || evidence.unknownRPMWaitSeconds > 0
    }
    private var slices: [Slice] {
        guard let total, total > 0 else { return [] }
        let e = evidence
        if metric == .time {
            return [Slice(id: "Moving", value: e.movingSeconds, color: CarPalColor.accent),
                    Slice(id: "Idling", value: e.runningWaitSeconds, color: CarPalColor.warning),
                    Slice(id: "Engine off", value: e.offWaitSeconds, color: .secondary),
                    Slice(id: "Stopped · RPM unknown", value: e.unknownRPMWaitSeconds, color: .purple),
                    Slice(id: "Unclassified", value: max(0, total - e.movingSeconds - e.waitingSeconds), color: .pink)]
                .filter { $0.value > 0.001 }
        }
        guard !partial else { return [] }
        // Transitions and the final stop can consume fuel too.
        let amount = min(total, idle ?? 0)
        return [Slice(id: "Other use", value: total - amount, color: CarPalColor.accent),
                Slice(id: "Idling", value: amount, color: CarPalColor.warning)].filter { $0.value > 0 }
    }
    private func label(_ value: Double) -> String {
        switch metric {
        case .time: elapsed(value)
        case .fuel: volume(value)
        case .cost: value > 0 && value < 0.005 ? "<$0.01" : value.formatted(.currency(code: "CAD"))
        }
    }

    // Assign display rounding to the remainder. The chart still uses unrounded shares.
    private func sliceLabel(_ slice: Slice) -> String {
        if metric == .cost, slice.id == "Other use", let cost, let idle,
           slice.value >= 0.005, idle >= 0.005 {
            let cents = (cost * 100).rounded(.toNearestOrEven) - (idle * 100).rounded(.toNearestOrEven)
            return label(cents / 100)
        }
        return label(slice.value)
    }

    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Trip breakdown").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About trip breakdown", message: "Idling means the engine ran while stopped between movements. Other fuel use includes driving and changes in speed. Time between different states or missing readings stays unclassified. Idle fuel is already in the total. Tap a slice or label for its share, then tap the centre to reset.")
                }
                Picker("Trip breakdown", selection: $metric) {
                    ForEach(Metric.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).onChange(of: metric) { selected = nil }
                if let total {
                    if !slices.isEmpty {
                        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 12))
                        layout {
                            donut(total)
                            legend
                        }
                    } else {
                        LabeledContent("Recorded total", value: label(total))
                        if let idle { LabeledContent("Recorded while idling", value: label(idle)) }
                    }
                    if metric == .time {
                        Text("Stopped · \(elapsed(evidence.waitingSeconds)) between movements").font(.footnote)
                    } else {
                        if partial {
                            Text("Partial breakdown · Fuel covered \(elapsed(evidence.idleFuelSeconds)) of \(elapsed(evidence.runningWaitSeconds)) observed idling.").foregroundStyle(CarPalColor.warning)
                        }
                        if evidence.runningWaitSeconds == 0 { Text("No confirmed idling between movements.") }
                        if summary.provisional { Text("Provisional estimate · Fuel and cost may be inaccurate.").foregroundStyle(CarPalColor.warning) }
                        if metric == .cost, let price { Text("CAD \(price.formatted(.number.precision(.fractionLength(3))))/L") }
                    }
                } else if summary.litres == nil {
                    Text("No usable trip fuel readings. Select Time to see recorded movement.")
                } else {
                    Text("No price available for this drive.")
                    Button("Set fuel price", action: editPrice).frame(minHeight: 44)
                }
            }.font(.subheadline)
        }
        WarmUpChart(evidence: evidence, duration: trip.duration)
        BeforeDriving(sample: trip.preDeparture)
    }

    private func donut(_ total: Double) -> some View {
        let active = slices.first { $0.id == selected }
        return ZStack {
            Chart(slices) { slice in
                SectorMark(angle: .value("Share", slice.value), innerRadius: .ratio(0.75))
                    .foregroundStyle(slice.color).opacity(active == nil || selected == slice.id ? 1 : 0.3)
            }
            .chartLegend(.hidden).accessibilityHidden(true)
            .onTapGesture { point in
                let angle = atan2(point.x - 71, 71 - point.y)
                var offset = (angle < 0 ? angle + 2 * .pi : angle) / (2 * .pi) * total
                for slice in slices {
                    offset -= slice.value
                    if offset <= 0 { selected = slice.id; break }
                }
            }
            Button { selected = nil } label: {
                VStack(spacing: 3) {
                    Text(active.map(sliceLabel) ?? label(total)).font(.headline).minimumScaleFactor(0.6).lineLimit(1)
                    Text(active.map { ($0.value / total).formatted(.percent.precision(.fractionLength(1))) } ?? (metric == .cost ? "Est. cost" : "Total " + metric.rawValue.lowercased())).font(.caption)
                }.frame(width: 98, height: 80)
            }.buttonStyle(.plain).accessibilityHint("Show the total")
        }.frame(width: 142, height: 142)
    }

    private var legend: some View {
        VStack(spacing: 0) {
            ForEach(slices) { slice in
                Button { selected = selected == slice.id ? nil : slice.id } label: {
                    HStack(spacing: 5) {
                        Circle().fill(slice.color).frame(width: 9, height: 9)
                        Text(slice.id)
                        Spacer(minLength: 2)
                        Text(sliceLabel(slice)).bold().monospacedDigit()
                    }.font(.footnote).frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected == slice.id ? .isSelected : [])
            }
        }
    }
}

private struct WarmUpChart: View {
    let evidence: TripEvidenceSummary
    let duration: Double
    @State private var selection: Double?
    private var points: [CoolantEvidencePoint] { evidence.coolantPoints }
    private var index: Int {
        let target = selection ?? evidence.referenceCrossingSeconds ?? 0
        return points.indices.min { abs(points[$0].time - target) < abs(points[$1].time - target) } ?? 0
    }
    private var outcome: String {
        if (evidence.departureCoolantDelay ?? .infinity) > 10 { return "Starting temperature unknown" }
        if evidence.coolantAlreadyAboveReference { return "Already at or above 80°C" }
        if let time = evidence.referenceCrossingSeconds { return elapsed(time) + " to reach 80°C" }
        if evidence.coolantCoverageBroken { return "Warm-up time unknown" }
        return "No reading reached 80°C"
    }
    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Engine temperature").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About engine temperature", message: "This chart shows coolant temperature while the engine ran. Time starts with the trip. The first reading at or above 80°C is a comparison point. It doesn’t tell you when the engine is ready or when it started.")
                }
                if let first = points.first {
                    Text(outcome).font(.subheadline.bold())
                    Text("First reading · \(Int(first.celsius))°C at \(elapsed(first.time))").font(.footnote)
                    plot
                    HStack {
                        Button { selection = points[max(0, index - 1)].time } label: {
                            Image(systemName: "chevron.left").frame(width: 44, height: 44)
                        }.disabled(index == 0).accessibilityLabel("Previous reading")
                        Spacer()
                        Text("\(elapsed(points[index].time)) · \(Int(points[index].celsius))°C")
                            .font(.subheadline.bold()).monospacedDigit()
                        Spacer()
                        Button { selection = points[min(points.count - 1, index + 1)].time } label: {
                            Image(systemName: "chevron.right").frame(width: 44, height: 44)
                        }.disabled(index == points.count - 1).accessibilityLabel("Next reading")
                    }.background(CarPalColor.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    Text("Minutes from departure · 80°C reference").font(.caption).foregroundStyle(.secondary)
                } else { Text("No coolant readings recorded while the engine ran.") }
            }
        }
    }
    private var plot: some View {
        Chart {
            RuleMark(y: .value("Reference", 80.0))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(CarPalColor.warning)
            ForEach(points.indices, id: \.self) { i in
                let point = points[i]
                LineMark(x: .value("Minutes", point.time / 60), y: .value("°C", point.celsius),
                         series: .value("Segment", point.segment))
                    .foregroundStyle(CarPalColor.accent)
                if i == index || ((i == 0 || points[i-1].segment != point.segment) &&
                                  (i == points.count-1 || points[i+1].segment != point.segment)) {
                    PointMark(x: .value("Minutes", point.time / 60), y: .value("°C", point.celsius))
                        .foregroundStyle(CarPalColor.accent)
                }
            }
        }
        .chartXScale(domain: 0...max(1, duration / 60))
        .chartLegend(.hidden)
        .frame(height: 136)
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Color.clear.contentShape(Rectangle()).onTapGesture { point in
                    if let frame = proxy.plotFrame,
                       let minutes: Double = proxy.value(atX: point.x - geometry[frame].minX) {
                        selection = minutes * 60
                    }
                }
            }
        }
    }
}

private struct BeforeDriving: View {
    let sample: DepartureEvidence?
    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Before driving").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About readings before driving", message: "Automatic monitoring starts collecting after your car connects and its identity is verified. Only uninterrupted readings while parked just before departure count. A cool engine reading alone can’t confirm a cold start.")
                }
                if let sample {
                    if let temp = sample.firstCoolantCelsius {
                        LabeledContent("First coolant reading", value: "\(Int(temp))°C")
                    }
                    Text("Engine runtime at first reading · \(elapsed(Double(sample.firstEngineRuntimeSeconds)))")
                    if sample.seconds > 0 {
                        LabeledContent("Engine running", value: elapsed(sample.seconds) + " observed")
                    }
                    if let fuel = sample.fuel {
                        LabeledContent("Fuel used", value: volume(fuel.litres))
                        if fuel.provisional == true { Text("Provisional fuel estimate").foregroundStyle(CarPalColor.warning) }
                        if fuel.seconds + 0.001 < sample.seconds {
                            Text("Partial fuel readings · \(elapsed(fuel.seconds)) covered").foregroundStyle(CarPalColor.warning)
                        }
                    } else { Text("Fuel use unavailable") }
                    Text("Earlier fuel use is unknown. These readings are separate from trip totals.").foregroundStyle(.secondary)
                } else { Text("No readings were recorded before this drive.") }
            }.font(.subheadline)
        }
    }
}
