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
                        if let points = trip.route, let region = historyRegion(points) {
                            Map(initialPosition: .region(region), interactionModes: []) {}
                                .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
                                .frame(height: 112)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .allowsHitTesting(false)
                                .accessibilityLabel("Saved trip area")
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

// Keep the view regional even for a single fix or a short drive.
private func historyRegion(_ points: [RoutePoint]) -> MKCoordinateRegion? {
    var bounds = MKMapRect.null
    for point in points where CLLocationCoordinate2DIsValid(point.coordinate) {
        bounds = bounds.union(MKMapRect(origin: MKMapPoint(point.coordinate), size: MKMapSize(width: 1, height: 1)))
    }
    guard !bounds.isNull else { return nil }
    let center = MKMapPoint(x: bounds.midX, y: bounds.midY).coordinate
    let metres = MKMetersPerMapPointAtLatitude(center.latitude)
    return MKCoordinateRegion(center: center,
                              latitudinalMeters: max(8000, bounds.height * metres * 1.4),
                              longitudinalMeters: max(8000, bounds.width * metres * 1.4))
}
