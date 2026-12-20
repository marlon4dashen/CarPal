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
    private let labels = ["engineFuelRate": "Fuel use · L/h", "coolantTemperature": "Coolant · °C", "vehicleSpeed": "Speed · km/h",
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
                DriverBrief(trip: trip)
                if trip.hasOBD {
                    FuelCard(summary: FuelSummary(trip: trip), vehicle: trip.vehicleID, simulated: trip.simulated)
                }
                if let points = trip.route, points.count >= 2 {
                    TripRouteMap(points: points)
                } else {
                    CarPalCard {
                        Label("Route unavailable", systemImage: "map").font(.headline)
                        Text(trip.missingRouteMessage).font(.callout).foregroundStyle(.secondary)
                    }
                }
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
                HStack {
                    speed(trip.usesGPS ? "GPS average" : "OBD average", trip.average)
                    speed(trip.usesGPS ? "GPS peak" : "OBD peak", trip.usesGPS ? trip.phone?.peak : trip.stats["vehicleSpeed"]?.peak)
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
                TripDebugExport(trip: trip)
            }.padding()
        }.background(CarPalCanvas()).navigationTitle("Trip Health Report").navigationBarTitleDisplayMode(.inline)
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
