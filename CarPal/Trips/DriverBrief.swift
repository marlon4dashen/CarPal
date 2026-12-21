import SwiftUI
import Charts
#if canImport(FoundationModels)
import FoundationModels
#endif

extension Trip {
    // Extractive summary. Only vetted, trip-specific sentences can reach the screen.
    var supportingFacts: [String] {
        var facts: [String] = []
        if let r = readiness, r.total > 0, r.completed == r.total {
            facts.append("At the last check, your car had completed all \(r.total) emissions self-checks.")
        }
        let engine = assessment(.engine)
        if !engine.warning, engine.confidence == .high || engine.confidence == .moderate,
           let temp = stats["coolantTemperature"], temp.peak < 110 {
            facts.append("Engine temperature peaked at \(temp.peak.formatted())°C across \(temp.count) readings, below CarPal’s 110°C alert threshold.")
        }
        let power = assessment(.electrical)
        if !power.warning, power.confidence != .unknown {
            facts.append(power.message)
        }
        return facts
    }

    func summaryDetail(index: Int) -> String? {
        let facts = supportingFacts
        return facts.indices.contains(index) ? facts[index] : nil
    }

    func onDeviceDetail() async -> String? {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *), SystemLanguageModel.default.availability == .available,
              supportingFacts.count >= 2 else { return nil }
        let facts = supportingFacts.enumerated().map { "\($0.offset) \($0.element)" }.joined(separator: "\n")
        let session = LanguageModelSession(instructions: """
        Build a short everyday driver's summary. Select the single most useful supporting sentence
        that adds information to the lead. Prefer actionable observations. Output only its zero-based index.
        """)
        guard let response = try? await session.respond(to: "Lead: \(driverTakeaway)\nChoices:\n\(facts)"),
              let index = Int(response.content.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return summaryDetail(index: index)
        #else
        return nil
        #endif
    }
}

struct DriverBrief: View {
    let trip: Trip
    @State private var selectedFact: String?

    private var checkDetails: String {
        var details = [String]()
        if trip.events.contains(where: { $0.region == .engine && $0.duration >= 10 }) {
            details.append("The engine stayed hot across several readings. CarPal flags temperatures of 110°C or higher for at least 10 seconds. Your car’s limit may differ.")
        } else if !trip.brief.attention, let fact = selectedFact ?? trip.supportingFacts.first {
            details.append(fact)
        }
        details.append(trip.codeChecks == 0 ? "No fault code check was recorded on this drive." : "Fault code checks · \(trip.codeChecks)")
        if let note = trip.coverageNote { details.append(note) }
        return details.joined(separator: "\n\n")
    }

    var body: some View {
        let brief = trip.brief
        let tint = brief.attention ? CarPalColor.warning : CarPalColor.accent
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(brief.title, systemImage: brief.attention ? "exclamationmark.triangle.fill" : "waveform.path.ecg")
                    .font(.title2.bold()).foregroundStyle(tint)
                Spacer()
                if trip.hasOBD {
                    CarPalInfo(title: "About this check", message: checkDetails)
                }
            }
            Text(brief.finding)
            Label(brief.next, systemImage: "arrow.right.circle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tint)
            Divider()
            Text(trip.tripLine(distance: !trip.hasOBD)).font(.subheadline.bold())
            if trip.coverageNote != nil {
                Label(trip.partial ? "Partial trip" : "Estimated end", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(18)
        .background(LinearGradient(colors: [tint.opacity(0.14), CarPalColor.surface],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 24))
        .task(id: trip.id) {
            selectedFact = nil
            guard !trip.brief.attention else { return }
            let fact = await trip.onDeviceDetail()
            if !Task.isCancelled { selectedFact = fact }
        }
    }
}

struct SystemTile: View {
    let item: TripAssessment
    var body: some View {
        let tint = item.warning ? CarPalColor.warning : item.confidence == .unknown ? CarPalColor.secondaryInk : CarPalColor.accent
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Image(systemName: item.region.symbol).font(.title2)
                Spacer()
                Image(systemName: item.warning ? "exclamationmark.triangle.fill" : "chevron.right")
                    .font(.caption.bold())
            }.foregroundStyle(tint)
            Text(item.region.rawValue).font(.headline)
            Text(item.title).font(.subheadline).foregroundStyle(item.warning ? tint : CarPalColor.ink)
            if let fraction = item.fraction {
                ProgressView(value: fraction).tint(CarPalColor.secondaryInk).accessibilityLabel("Time sampled")
            }
            Text(item.coverage).font(.caption).foregroundStyle(.secondary)
            if item.confidence != .unknown {
                Text(item.confidence.rawValue + " confidence").font(.caption.weight(.medium))
            }
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(CarPalColor.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(tint.opacity(item.warning ? 0.65 : 0.14)))
            .accessibilityElement(children: .combine)
    }
}

struct SystemEvidence: View {
    let trip: Trip
    let item: TripAssessment

    var body: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.message)
                Label(item.coverage, systemImage: "clock")
                HStack {
                    Label("Confidence · " + item.confidence.rawValue, systemImage: "chart.bar.fill")
                    Spacer()
                    CarPalInfo(title: "About confidence", message: item.basis)
                }
                if item.region == .engine || item.region == .electrical {
                    let engine = item.region == .engine
                    let key = engine ? "coolantTemperature" : "controlModuleVoltage"
                    if let stat = trip.stats[key] {
                        Text(String(format: "%.1f – %.1f ", stat.minimum, stat.peak) + (engine ? "°C" : "V"))
                            .font(.headline.monospacedDigit())
                        Chart(trip.frames, id: \.time) { frame in
                            if let value = frame.values[key] {
                                PointMark(x: .value("Time", frame.time), y: .value("Reading", value))
                                    .foregroundStyle(CarPalColor.accent)
                            }
                        }.frame(height: 120)
                    }
                }
                if item.region == .emissions {
                    Text("Fault code checks · \(trip.codeChecks)")
                    if let r = trip.readiness {
                        Text("Check engine light at last check · " + (r.lightOn ? "On" : "Off"))
                        Text("Self-checks completed · \(r.completed) of \(r.total)")
                    }
                }
            }
        }
    }
}
