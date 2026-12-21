import SwiftUI
import SwiftData
import Charts

struct TripHistory: View {
    @Query private var rows: [TripRecord]
    let vehicle: UUID
    let simulated: Bool
    let monitor: TripMonitor
    let open: (UUID) -> Void

    init(vehicle: UUID, simulated: Bool, monitor: TripMonitor, open: @escaping (UUID) -> Void) {
        self.vehicle = vehicle
        self.simulated = simulated
        self.monitor = monitor
        self.open = open
        let personal = TripMonitor.personalID
        _rows = Query(filter: #Predicate<TripRecord> {
            ($0.vehicleID == vehicle || $0.vehicleID == personal) && $0.simulated == simulated && $0.finished
        }, sort: \TripRecord.start, order: .reverse)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Label(simulated ? "Simulated trips" : monitor.status, systemImage: "road.lanes")
                    .foregroundStyle(CarPalColor.accent)
                if let last = monitor.lastReading {
                    CarPalCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Last trip reading • \(last.formatted(date: .omitted, time: .standard))")
                            if monitor.endingAfterStop {
                                Text("Saving automatically at the last stationary reading.").font(.callout)
                            } else if let id = monitor.interruptedID, let end = monitor.deadline {
                                Text("If readings don’t resume by \(end.formatted(date: .omitted, time: .standard)), CarPal will save a partial report when it can run.").font(.callout)
                                Button("End trip and save partial report") { monitor.finishInterrupted(id) }
                            }
                        }
                    }
                } else if rows.isEmpty {
                    ContentUnavailableView("No trips yet", systemImage: "car.side",
                        description: Text("Enable phone detection in Settings or drive with a verified adapter."))
                }
                if vehicle != TripMonitor.personalID {
                    NavigationLink {
                        DrivingInsightsView(vehicle: vehicle, simulated: simulated)
                    } label: {
                        CarPalCard {
                            HStack {
                                Label("Driving insights", systemImage: "chart.xyaxis.line")
                                    .font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold())
                            }.foregroundStyle(CarPalColor.accent)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("trip.insights")
                }
                ForEach(rows) { row in
                    let latest = row.id == rows.first?.id
                    Button { open(row.id) } label: {
                        CarPalCard {
                            VStack(alignment: .leading, spacing: 8) {
                                if latest {
                                    HStack {
                                        Text("Latest trip").font(.carPalEyebrow)
                                        Spacer()
                                        Text("\(row.eventCount) \(row.eventCount == 1 ? "event" : "events")").font(.caption)
                                        Image(systemName: "chevron.right").font(.caption.bold())
                                    }.foregroundStyle(CarPalColor.accent)
                                }
                                if row.vehicleID == TripMonitor.personalID {
                                    Label("Phone trip", systemImage: "iphone").font(.caption)
                                }
                                Text(row.start.formatted()).font(.headline)
                                if latest, let trip = row.trip {
                                    let brief = trip.brief
                                    Label(brief.title, systemImage: brief.attention ? "exclamationmark.triangle.fill" : "waveform.path.ecg")
                                        .foregroundStyle(brief.attention ? CarPalColor.warning : CarPalColor.accent)
                                    Text(trip.detail).font(.subheadline)
                                } else {
                                    Text(row.detail.contains("Incomplete") ? (row.trip?.detail ?? row.detail) : row.detail).font(.subheadline)
                                    Label("\(row.title) · \(row.eventCount) \(row.eventCount == 1 ? "event" : "events")",
                                          systemImage: row.eventCount > 0 ? "exclamationmark.triangle" : "waveform.path.ecg")
                                        .foregroundStyle(row.eventCount > 0 ? CarPalColor.warning : CarPalColor.ink)
                                }
                            }
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier(latest ? "trip.latest" : "trip.row")
                }
            }.padding()
        }.background(CarPalCanvas()).navigationTitle("Trip History")
    }
}

struct TripReport: View {
    let trip: Trip
    let supportsModel: Bool
    @Environment(\.modelContext) private var context
    @State private var role: TravelRole?
    @State private var tagError = false
    private var selectedRole: TravelRole { role ?? trip.role ?? .unknown }
    private var comparisonTrip: Trip {
        var snapshot = trip
        snapshot.role = selectedRole
        return snapshot
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chart = "coolantTemperature"
    private let labels = ["massAirFlow": "Air flow · g/s", "engineFuelRate": "Fuel use · L/h", "coolantTemperature": "Coolant · °C", "vehicleSpeed": "Speed · km/h",
                          "engineRPM": "Engine · rpm", "controlModuleVoltage": "Module · V",
                          "engineLoad": "Engine load · %", "shortTermFuelTrim": "Short trim · %",
                          "longTermFuelTrim": "Long trim · %", "throttlePosition": "Throttle · %"]
    private var regions: [NX300VehicleRegion] {
        NX300VehicleRegion.allCases.sorted { trip.status($0) == "Warning" && trip.status($1) != "Warning" }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text((trip.simulated ? "Simulation • " : "") + trip.identity).font(.headline)
                Text(trip.start.formatted() + " – " + trip.endTime.formatted(date: .omitted, time: .standard))
                    .font(.subheadline)
                if trip.phone != nil || trip.hasOBD {
                    Text("How did you travel?").font(.subheadline)
                    Picker("Travel mode", selection: Binding(get: { selectedRole }, set: { value in
                        do {
                            try TripRecord.tag(trip, role: value, in: context)
                            role = value
                            tagError = false
                        } catch { tagError = true }
                    })) {
                        ForEach(TravelRole.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.menu).accessibilityIdentifier("trip.travelMode")
                    if tagError { Text("Couldn’t save travel mode. Try again.") }
                }
                Text(page.rawValue).font(.title2.bold())
                switch page {
                case .habits:
                    habits
                case .health:
                    DriverBrief(trip: comparisonTrip)
                    systems
                case .efficiency:
                    if trip.hasOBD {
                        FuelCard(summary: FuelSummary(trip: comparisonTrip), vehicle: trip.vehicleID, simulated: trip.simulated)
                    } else {
                        Text(trip.tripLine(distance: true))
                        Text("Your phone recorded this trip. Fuel use needs readings from the car.")
                    }
                }
                TripDebugExport(trip: trip)
            }.padding()
        }.id(page)
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .background(CarPalCanvas()).navigationTitle("Trip report").navigationBarTitleDisplayMode(.inline)
    }

    private enum Page: String, CaseIterable {
        case habits = "Driving habits", health = "Vehicle health", efficiency = "Ownership efficiency"
        var label: String {
            switch self {
            case .habits: "Habits"
            case .health: "Health"
            case .efficiency: "Efficiency"
            }
        }
        var icon: String {
            switch self {
            case .habits: "steeringwheel"
            case .health: "heart.text.square"
            case .efficiency: "fuelpump"
            }
        }
    }
    @State private var page = Page.habits

    private var footer: some View {
        HStack(spacing: 4) {
            ForEach(Page.allCases, id: \.self) { item in
                let warning = item == .health && !trip.events.isEmpty
                Button { page = item } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon).font(.title3)
                            .overlay(alignment: .topTrailing) {
                                if warning { Circle().fill(CarPalColor.warning).frame(width: 9, height: 9).offset(x: 6) }
                            }
                        Text(item.label).font(.caption.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(page == item ? CarPalColor.accent : Color.primary)
                    .background(page == item ? CarPalColor.accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                .accessibilityLabel(item.rawValue + (warning ? ", warning" : ""))
                .accessibilityIdentifier("report." + item.label)
                .accessibilityAddTraits(page == item ? .isSelected : [])
            }
        }.padding(8).background(.regularMaterial)
    }

    #if DEBUG
    @State private var previewEvents = false
    #else
    private var previewEvents: Bool { false }
    #endif

    private func resolveEvent(_ event: DrivingHabits.Event) -> DrivingHabits.Event {
        if event.seconds == nil, !previewEvents,
           let match = trip.replaySavedHabits()?.events.first(where: { $0.time == event.time && $0.kind == event.kind }) {
            return match
        } else {
            return event
        }
    }

    private var displayedHabits: DrivingHabits? {
        #if DEBUG
        if previewEvents { return trip.replaySavedHabits(criteria: .preview) }
        #endif
        return trip.reportHabits
    }

    @ViewBuilder private var habits: some View {
        let driver = selectedRole == .driver
        let analysis = driver ? displayedHabits : nil
        let events = analysis?.events ?? []
        Text(comparisonTrip.tripLine(distance: true)).font(.subheadline.bold())
        #if DEBUG
        if driver && trip.hasOBD {
            Toggle("Preview more events", isOn: $previewEvents)
                .accessibilityIdentifier("habits.preview")
                .onDisappear { previewEvents = false }
            if previewEvents {
                Label("Preview · More sensitive checks. Saved results and weekly counts stay the same.", systemImage: "eye")
                    .font(.callout).foregroundStyle(CarPalColor.accent)
                    .accessibilityIdentifier("habits.previewNote")
            }
        }
        #endif
        if let points = trip.route, points.count >= 2 {
            TripRouteMap(points: points, events: events, preview: previewEvents, resolve: resolveEvent).id(previewEvents)
        } else {
            CarPalCard {
                Label("Route unavailable", systemImage: "map").font(.headline)
                Text(trip.missingRouteMessage).font(.callout).foregroundStyle(.secondary)
            }
        }
        if !driver {
            Text(selectedRole == .unknown ? "If you drove, choose Driver above to see your driving habits." : "This trip doesn’t count toward your driving habits.")
        } else if let data = analysis, data.seconds > 0 {
            CarPalCard {
                VStack(alignment: .leading, spacing: 12) {
                    if previewEvents {
                        Label("Preview counts", systemImage: "eye").foregroundStyle(CarPalColor.accent)
                    }
                    ForEach(DrivingHabits.Kind.allCases, id: \.self) { kind in
                        HStack {
                            Label(kind.rawValue, systemImage: kind.icon)
                            Spacer()
                            Text(kind == .stop && !data.hasRPM ? "—" : "\(events.filter { $0.kind == kind }.count)").bold()
                        }
                    }
                    if previewEvents || trip.habits == nil {
                        let checked = Duration.seconds(data.seconds.rounded(.down)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
                        let total = Duration.seconds(trip.duration.rounded(.up)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
                        Text("Checked \(checked) of \(total) using saved speeds. Some events may be missing.")
                            .font(.callout).foregroundStyle(CarPalColor.secondaryInk)
                            .accessibilityIdentifier("habits.replay")
                        if events.isEmpty { Text("No events found in the parts we checked.").font(.callout) }
                    } else {
                        Text("Based on \(Int(data.seconds)) seconds of closely spaced speed readings.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    let stopTime = previewEvents ? "15 seconds" : "two minutes"
                    Text(data.hasRPM ? "Long stops include traffic with the engine running for at least \(stopTime)." : "We couldn’t tell when the engine was running.")
                        .font(.caption).foregroundStyle(.secondary)
                    if !events.isEmpty {
                        DisclosureGroup(previewEvents ? "Preview times" : "When it happened") {
                            ForEach(events) { event in
                                EventTooltipButton(event: event, preview: previewEvents, resolve: resolveEvent) {
                                    HStack {
                                        Label(event.kind.rawValue, systemImage: event.kind.icon)
                                        Spacer()
                                        Text(event.displayTime.formatted(date: .omitted, time: .standard))
                                        Image(systemName: "chevron.right")
                                    }.font(.subheadline).frame(minHeight: 44).contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityIdentifier("trip.eventRow")
                            }
                        }
                    }
                }
            }.id(previewEvents)
        } else {
            Text(trip.frames.filter { $0.speed != nil }.count < 2
                 ? "Too few speed readings were saved to check driving events."
                 : "We couldn’t find reliable speed readings close enough together to check this drive.")
                .accessibilityIdentifier("habits.unavailable")
        }
        HStack {
            speed(trip.usesGPS ? "GPS average" : "Average speed", trip.average)
            speed(trip.usesGPS ? "GPS peak" : "Peak speed", trip.usesGPS ? trip.phone?.peak : trip.stats["vehicleSpeed"]?.peak)
        }
    }

    @ViewBuilder private var systems: some View {
        if trip.hasOBD {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(regions) { region in
                    NavigationLink {
                        TripInspection(trip: trip, supportsModel: supportsModel, selected: region)
                    } label: {
                        SystemTile(item: trip.assessment(region))
                    }.buttonStyle(.plain).accessibilityIdentifier("trip." + region.rawValue)
                }
            }
        }
        if trip.hasOBD {
            DisclosureGroup("Sensor details") {
                if selectedRole != .passenger && selectedRole != .transit && trip.vehicleID != TripMonitor.personalID {
                    DriveComparisonView(trip: comparisonTrip).id(trip.id)
                }
                Text(trip.coverageSummary).font(.caption)
                if !trip.observations.isEmpty {
                    CarPalCard {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(trip.observations, id: \.self) { Text($0).font(.caption.monospacedDigit()) }
                        }
                    }
                }
                if !trip.stats.isEmpty {
                    CarPalCard {
                        Picker("Sensor", selection: $chart) {
                            ForEach(trip.stats.keys.sorted(), id: \.self) { key in
                                Text(labels[key] ?? key).tag(key)
                            }
                        }
                        Chart(trip.frames, id: \.time) { frame in
                            if let value = frame.values[chart] {
                                PointMark(x: .value("Time", frame.time), y: .value("Reading", value))
                                    .foregroundStyle(CarPalColor.accent)
                            }
                        }.frame(height: 155)
                    }.onAppear {
                        if trip.stats[chart] == nil { chart = trip.stats.keys.sorted().first ?? "vehicleSpeed" }
                    }
                }
            }
            if !trip.events.isEmpty { Text("Detected events").font(.headline) }
            ForEach(trip.events) { event in
                CarPalCard { TripEvidence(event: event) }
            }
        }
    }

    private func speed(_ title: String, _ value: Double?) -> some View {
        CarPalCard {
            Text(title).font(.caption)
            Text(value.map { String(format: "%.1f km/h", $0) } ?? "—").font(.headline)
        }
    }
}

private struct TripEvidence: View {
    let event: TripEvent
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(event.time.formatted(date: .omitted, time: .standard)) · \(event.severity) · \(event.region?.rawValue ?? "Diagnostic")")
                .foregroundStyle(CarPalColor.warning).font(.subheadline.bold())
            Text(event.evidence)
            if event.duration > 0 { Text("Observed for \(Int(event.duration)) s").font(.caption) }
            Text(event.action).font(.callout)
        }
    }
}

private struct TripInspection: View {
    let trip: Trip
    let supportsModel: Bool
    @State var selected: NX300VehicleRegion?
    @State private var loading = true
    @State private var error: String?
    @State private var reset = 0
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text((trip.simulated ? "Simulated • " : "Historical • ") + trip.start.formatted()).font(.headline)
                if supportsModel && error == nil {
                    InteractiveVehicle3DView(hoodOpen: false, isLoading: $loading, loadError: $error,
                        resetToken: $reset, selectedRegion: $selected,
                        warningRegions: Set(trip.events.compactMap(\.region)), interactive: true,
                        onTire: { _ in selected = .tires })
                        .frame(height: 300).accessibilityIdentifier("trip.model")
                        .overlay { if loading { ProgressView() } }
                } else { Text("3D model unavailable for this vehicle") }
                if let selected {
                    let item = trip.assessment(selected)
                    Label(selected.rawValue + " · " + item.title, systemImage: selected.symbol).font(.headline)
                    SystemEvidence(trip: trip, item: item)
                    ForEach(trip.events.filter { $0.region == selected }) { event in
                        CarPalCard { TripEvidence(event: event) }
                    }
                }
            }.padding()
        }.background(CarPalCanvas()).navigationTitle("Trip inspection").navigationBarTitleDisplayMode(.inline)
    }
}

struct EventTooltipButton<Content: View>: View {
    let event: DrivingHabits.Event
    let preview: Bool
    let resolve: (DrivingHabits.Event) -> DrivingHabits.Event
    @ViewBuilder let content: () -> Content
    @State private var selection: DrivingHabits.Event?

    var body: some View {
        Button { selection = resolve(event) } label: { content() }
            .popover(item: $selection) { selected in
                DrivingEventDetail(event: selected, preview: preview)
                    .presentationCompactAdaptation(.popover)
            }
    }
}

private struct DrivingEventDetail: View {
    let event: DrivingHabits.Event
    let preview: Bool
    private var timing: String {
        let start = event.displayTime.formatted(date: .omitted, time: .standard)
        if let end = event.stopEnd {
            return start + " – " + end.formatted(date: .omitted, time: .standard)
        }
        return event.kind == .stop ? "Detected at " + start : start
    }

    private var detail: String {
        guard let seconds = event.seconds else { return "This drive saved only the event type and time." }
        let duration = seconds.formatted(.number.precision(.fractionLength(0...1))) + " s"
        if event.kind == .stop {
            let elapsed = Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
            return "Stopped with the engine running for \(elapsed)."
        }
        guard let from = event.fromSpeed, let to = event.toSpeed else { return "Speed readings unavailable." }
        let verb = event.kind == .slowdown ? "Slowed" : "Sped up"
        return "\(verb) from \(from.formatted()) to \(to.formatted()) km/h in \(duration)."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(event.kind.rawValue, systemImage: event.kind.icon).font(.headline)
            Text(detail).font(.subheadline).accessibilityIdentifier("trip.eventDetail")
            Text((preview ? "Preview · " : "") + timing)
                .font(.caption).foregroundStyle(.secondary)
            if event.kind != .stop {
                Label("Speed limit unavailable", systemImage: "speedometer")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 245, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
    }
}
