import MapKit
import SwiftUI

struct HistoryCard: View {
    let row: TripRecord
    let latest: Bool
    let open: () -> Void
    @Environment(\.modelContext) private var context
    @State private var failed: TravelRole?

    var body: some View {
        let trip = row.trip
        CarPalCard {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 8) {
                    if latest { Text("Latest trip").font(.carPalEyebrow).foregroundStyle(CarPalColor.accent) }
                    if row.vehicleID == TripMonitor.personalID || trip?.hasOBD == false {
                        Label("Phone trip", systemImage: "iphone").font(.caption)
                    }
                    HStack {
                        Text(row.start.formatted()).font(.headline)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                    }
                    if let trip {
                        let brief = latest ? trip.brief : nil
                        let attention = brief?.attention ?? (row.eventCount > 0 || row.title == "Needs attention")
                        metrics(trip)
                        if let route = trip.route {
                            HistoryRoutePreview(points: route, events: trip.role == .driver ? trip.reportHabits?.events ?? [] : [])
                        }
                        Text(brief?.title ?? row.title).font(.subheadline)
                            .foregroundStyle(attention ? CarPalColor.warning : CarPalColor.ink)
                        if trip.endReason == .readingsLost && trip.continuousToLastReading {
                            Text("Estimated end").font(.caption)
                        } else if trip.partial {
                            Label("Incomplete", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(CarPalColor.warning)
                        }
                    } else {
                        Text(row.detail)
                        Text(row.title)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier(latest ? "trip.latest" : "trip.row")
            Divider().padding(.top, 8)
            HStack {
                Label(row.eventCount == 1 ? "1 event" : "\(row.eventCount) events", systemImage: "waveform.path.ecg")
                    .font(.footnote).foregroundStyle(row.eventCount > 0 ? CarPalColor.warning : CarPalColor.secondaryInk)
                Spacer()
                if let trip, trip.phone != nil || trip.hasOBD {
                    let current = trip.role ?? .unknown
                    Menu {
                        ForEach(TravelRole.allCases, id: \.self) { role in
                            Button { save(trip, role) } label: {
                                if role == current { Label(role.rawValue, systemImage: "checkmark") }
                                else { Text(role.rawValue) }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(current.rawValue)
                            Image(systemName: "chevron.down").font(.caption.bold())
                        }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Travel type, \(current.rawValue), \(row.start.formatted())")
                        .accessibilityIdentifier("trip.travelMode")
                }
            }
            if let failed, let trip {
                HStack {
                    Text("Couldn’t save travel type.").font(.footnote)
                    Button("Retry") { save(trip, failed) }.frame(minHeight: 44)
                }
            }
        }
    }

    private func metrics(_ trip: Trip) -> some View {
        let km = HistoryFacts(trip).km.map { "≈ " + $0.formatted(.number.precision(.fractionLength(2))) + " km" } ?? "Distance unavailable"
        let time = Duration.seconds(trip.duration).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
        return Text("\(km) · \(time)").font(.subheadline.weight(.semibold))
    }

    private func save(_ trip: Trip, _ role: TravelRole) {
        do {
            try TripRecord.tag(trip, role: role, in: context)
            failed = nil
        } catch { failed = role }
    }
}

private struct HistoryRoutePreview: View {
    let points: [RoutePoint]
    let events: [DrivingHabits.Event]

    var body: some View {
        let fixes = points.filter { CLLocationCoordinate2DIsValid($0.coordinate) }
        if let first = fixes.first, let last = fixes.last {
            let locations = events.compactMap { $0.nearby(fixes) }
            Map(initialPosition: .region(region(fixes)), interactionModes: []) {
                ForEach(RoutePoint.segments(fixes), id: \.first?.time) { segment in
                    if segment.count > 1 {
                        MapPolyline(coordinates: segment.map(\.coordinate)).stroke(.blue, lineWidth: 3)
                    }
                }
                ForEach(locations.indices, id: \.self) { index in
                    Annotation("Driving event", coordinate: locations[index].coordinate) {
                        Circle().fill(.yellow).frame(width: 8, height: 8).overlay(Circle().stroke(.black))
                    }.annotationTitles(.hidden)
                }
                if fixes.count == 1 {
                    pin(first, "Recorded location", "mappin", .white)
                } else {
                    pin(first, "First recorded location", "circle", .white)
                    pin(last, "Last recorded location", "flag.checkered", .black)
                }
            }
            .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(fixes.count == 1 ? "Recorded location" : "Recorded route with first and last locations")
        }
    }

    private func pin(_ point: RoutePoint, _ title: String, _ symbol: String, _ color: Color) -> some MapContent {
        Annotation(title, coordinate: point.coordinate) {
            Image(systemName: symbol).font(.system(size: 12, weight: .heavy))
                .foregroundStyle(color == .black ? Color.white : Color.black).frame(width: 21, height: 21)
                .background(color, in: Circle()).overlay(Circle().stroke(color == .black ? Color.white : Color.black, lineWidth: 1.5))
                .shadow(radius: 2)
        }.annotationTitles(.hidden)
    }

    private func region(_ fixes: [RoutePoint]) -> MKCoordinateRegion {
        var bounds = MKMapRect.null
        for fix in fixes {
            bounds = bounds.union(MKMapRect(origin: MKMapPoint(fix.coordinate), size: MKMapSize(width: 1, height: 1)))
        }
        let center = MKMapPoint(x: bounds.midX, y: bounds.midY).coordinate
        let metres = MKMetersPerMapPointAtLatitude(center.latitude)
        return MKCoordinateRegion(center: center,
                                  latitudinalMeters: max(350, bounds.height * metres * 1.8),
                                  longitudinalMeters: max(350, bounds.width * metres * 1.5))
    }
}
