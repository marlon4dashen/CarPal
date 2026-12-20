import SwiftData
import SwiftUI

struct DrivingInsightsView: View {
    let vehicle: UUID
    let simulated: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @State private var week: FuelSummary?
    @State private var summary: DrivingInsights?
    @State private var route: (days: Int, medianMinutes: Int, km: Double)?
    @State private var vehicleName = ""
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if failed {
                    Label("Couldn’t read all saved trips. Reopen insights to try again.", systemImage: "exclamationmark.circle")
                }
                if let data = summary {
                    VStack(alignment: .leading, spacing: 5) {
                        Text((simulated ? "Simulation · " : "") + vehicleName).font(.headline)
                    }
                    if let week {
                        FuelCard(summary: week, vehicle: vehicle, simulated: simulated, weekly: true)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text("30-day trends").font(.headline)
                        Text(period(data.start, data.anchor) + " · Updated weekly")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if data.current.count > 0 { profile(data) }
                    if let warning = data.warnings.first {
                        CarPalCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Repeated warning", systemImage: "exclamationmark.triangle")
                                    .font(.headline).foregroundStyle(CarPalColor.warning)
                                Text("Your car reported the same warning on \(warning.count) of \(data.checked) checked drives.")
                                Text("This may be one stored warning. Open Warning details for dates to share at your next service.")
                                    .font(.callout).foregroundStyle(.secondary)
                                DisclosureGroup("Warning details") {
                                    ForEach(data.warnings.indices, id: \.self) { i in
                                        let item = data.warnings[i]
                                        Text("\(item.code) · \(item.state) · \(item.count) drives\n\(date(item.first)) – \(date(item.last))")
                                            .font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                                    }
                                }
                            }
                        }
                    }
                    if data.current.count == 0 {
                        ContentUnavailableView("No driver trips in the previous 30 days", systemImage: "steeringwheel",
                            description: Text("Open a trip with car readings and choose Driver if you drove. New trips appear next week."))
                    }
                    if let route {
                        CarPalCard {
                            Label("A frequent route · ≈ \(route.km.formatted(.number.precision(.fractionLength(1)))) km", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                                .font(.headline)
                            Text("Typical time · \(route.medianMinutes) min across \(route.days) days")
                                .padding(.top, 6)
                        }
                    }
                    if data.current.stopsCount > 0 {
                        stops(data.current)
                    }
                } else if !failed { ProgressView() }
            }.padding()
        }.background(CarPalCanvas()).navigationTitle("Driving insights")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: phase) {
                guard phase == .active else { return }
                do { try await load() }
                catch { if !Task.isCancelled { failed = true } }
            }
    }

    private func date(_ value: Date) -> String {
        value.formatted(.dateTime.month(.abbreviated).day().year())
    }

    private func period(_ start: Date, _ end: Date) -> String {
        date(start) + " – " + date(end.addingTimeInterval(-1))
    }

    private func profile(_ data: DrivingInsights) -> some View {
        let p = data.current
        let duration = Duration.seconds(p.seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        return CarPalCard {
            VStack(alignment: .leading, spacing: 12) {
                Label(p.count == 1 ? "1 drive" : "\(p.count) drives", systemImage: "road.lanes")
                    .font(.title.bold()).foregroundStyle(CarPalColor.accent)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 20) { totals(duration, p.km) }
                    VStack(alignment: .leading) { totals(duration, p.km) }
                }.font(.headline)
                Divider()
                Text("Drives under 10 minutes").font(.headline)
                bar("This period", p)
                if data.canCompare {
                    bar("Previous 30 days", data.prior)
                    Text(period(data.priorStart, data.start)).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("We need at least five drives in each 30-day period to compare.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private func totals(_ duration: String, _ distance: Double?) -> some View {
        Label(duration, systemImage: "clock")
        if let distance {
            Label("≈ \(distance.formatted(.number.precision(.fractionLength(1)))) km", systemImage: "arrow.left.and.right")
        }
    }

    private func bar(_ label: String, _ p: DrivingInsights.Profile) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(label) · \(p.shortCount) of \(p.count)").font(.subheadline)
            ProgressView(value: Double(p.shortCount), total: Double(p.count)).accessibilityHidden(true)
        }
    }

    private func stops(_ p: DrivingInsights.Profile) -> some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("Stopped with the engine running", systemImage: "pause.circle").font(.headline)
                if p.beforeCount > 0 {
                    stopLine("Before moving", p.beforeSeconds, p.beforeCount)
                }
                stopLine("During the drive", p.duringSeconds, p.stopsCount)
                Text("Estimates from closely spaced readings. Stops can include traffic lights.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func stopLine(_ label: String, _ seconds: Double, _ count: Int) -> some View {
        let duration = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
        return Text(label + " · " + duration + (count == 1 ? " over 1 drive" : " over \(count) drives"))
    }

    private func load() async throws {
        let now = Date.now
        var data = DrivingInsights(vehicle: vehicle, simulated: simulated, now: now)
        var ownership = FuelSummary(vehicle: vehicle, simulated: simulated, now: now)
        var paths = RepeatedRoute()
        var name = "Vehicle history"
        let id = vehicle, demo = simulated, from = data.priorStart, until = now
        var query = FetchDescriptor<TripRecord>(predicate: #Predicate {
            $0.vehicleID == id && $0.simulated == demo && $0.finished && $0.start >= from && $0.start < until
        }, sortBy: [SortDescriptor(\.start, order: .reverse)])
        query.includePendingChanges = false
        let records = try context.fetch(query, batchSize: 8)
        var missing = false
        for row in records {
            await Task.yield()
            try Task.checkCancellation()
            guard let trip = row.trip, trip.id == row.id, trip.vehicleID == id, trip.simulated == demo else { missing = true; continue }
            if name == "Vehicle history" { name = trip.name }
            ownership.include(trip)
            if data.include(trip) { paths.include(trip) }
        }
        try Task.checkCancellation()
        vehicleName = name
        week = ownership
        summary = data
        route = paths.result
        failed = missing
    }
}
