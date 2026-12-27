import SwiftData
import SwiftUI

struct DrivingInsightsView: View {
    let vehicle: UUID
    let simulated: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @State private var thisWeek = HabitWeek()
    @State private var lastWeek = HabitWeek()
    @State private var week: FuelSummary?
    @State private var summary: DrivingInsights?
    @State private var route: (days: Int, medianMinutes: Int, km: Double)?
    @State private var vehicleName = ""
    @State private var failed = false
    @State private var revision = 0

    private struct RefreshKey: Equatable {
        let vehicle: UUID
        let simulated: Bool
        let phase: ScenePhase
        let revision: Int
    }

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
                    weeklyHabits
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
                            description: Text("In Trip History, choose Driver for trips you drove with car readings. New trips appear next week."))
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
            .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave, object: context)) { _ in
                revision += 1
            }
            .task(id: RefreshKey(vehicle: vehicle, simulated: simulated, phase: phase, revision: revision)) {
                guard phase == .active else { return }
                do {
                    try await load()
                    while !Task.isCancelled {
                        let now = Date.now
                        guard let nextWeek = Calendar.current.dateInterval(of: .weekOfYear, for: now)?.end else { return }
                        try await Task.sleep(for: .seconds(max(1, nextWeek.timeIntervalSince(now))))
                        try await load()
                    }
                } catch { if !Task.isCancelled { failed = true } }
            }
    }

    private var weeklyHabits: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Driving habits", systemImage: "steeringwheel").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About weekly counts", message: "Both weeks end at the same day and time. Only recorded parts of trips marked Driver count. A dash means there’s no data to compare.")
                }
                if thisWeek.drives + lastWeek.drives == 0 {
                    Text("In Trip History, choose Driver for trips with recent speed readings to see your weekly counts.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                        GridRow {
                            Text("Recorded").gridColumnAlignment(.leading)
                            Text("This week").gridColumnAlignment(.trailing)
                            Text("Last week").gridColumnAlignment(.trailing)
                        }.font(.caption).foregroundStyle(.secondary)
                        GridRow {
                            Text("Drives checked")
                            Text(thisWeek.drives.formatted())
                            Text(lastWeek.drives.formatted())
                        }
                        ForEach(DrivingHabits.Kind.allCases, id: \.self) { kind in
                            GridRow {
                                Label(kind.rawValue, systemImage: kind.icon)
                                Text(habitCount(thisWeek, kind))
                                Text(habitCount(lastWeek, kind))
                            }
                        }
                        GridRow {
                            Text("Total events")
                            Text(habitCount(thisWeek))
                            Text(habitCount(lastWeek))
                        }.bold()
                    }.font(.subheadline).monospacedDigit()
                    let replayed = thisWeek.replayed + lastWeek.replayed
                    if replayed > 0 {
                        Text("Some events may be missing").font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("habits.weekReplay")
                    }
                }
            }
        }
    }

    private func habitCount(_ week: HabitWeek, _ kind: DrivingHabits.Kind? = nil) -> String {
        guard week.drives > 0, kind != .stop || week.rpmDrives > 0 else { return "—" }
        return (kind.map { week.counts[$0, default: 0] } ?? week.total).formatted()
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
                HStack {
                    Label("Estimated time stopped", systemImage: "pause.circle").font(.headline)
                    Spacer()
                    CarPalInfo(title: "About stopped time", message: "This includes time stopped with the engine running, even at traffic lights. Gaps in readings are excluded.")
                }
                if p.beforeCount > 0 {
                    stopLine("Before moving", p.beforeSeconds, p.beforeCount)
                }
                stopLine("During the drive", p.duringSeconds, p.stopsCount)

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
        var current = HabitWeek(), prior = HabitWeek()
        let calendar = Calendar.current
        let previousStart = calendar.date(byAdding: .weekOfYear, value: -1, to: ownership.start)
        let previousEnd = calendar.date(byAdding: .weekOfYear, value: -1, to: now)
        var seen = Set<UUID>()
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
            guard seen.insert(trip.id).inserted else { continue }
            current.include(trip, from: ownership.start, until: now)
            if let previousStart, let previousEnd {
                prior.include(trip, from: previousStart, until: previousEnd)
            }
            ownership.include(trip)
            if data.include(trip) { paths.include(trip) }
        }
        try Task.checkCancellation()
        vehicleName = name
        thisWeek = current
        lastWeek = prior
        week = ownership
        summary = data
        route = paths.result
        failed = missing
    }
}
