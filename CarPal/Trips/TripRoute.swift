import CoreLocation
import MapKit
import CoreMotion
import SwiftUI

struct RoutePoint: Codable {
    let time: Date
    let latitude: Double
    let longitude: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

extension Trip {
    var missingRouteMessage: String {
        if route?.count == 1 { return "Only one usable GPS point was saved. A route needs at least two." }
        if routeStatus == .collecting, let log = diagnostics {
            if !log.precise { return "Precise Location was off. Check CarPal’s location settings." }
            if log.fixes == 0 {
                return log.failures > 0 ? "Location services reported an error. No fixes arrived." :
                    "No location updates arrived during this trip. Check background location access."
            }
            if log.inaccurate > 0 || log.stale > 0 {
                return "Location updates arrived but were too old or imprecise to map this drive."
            }
        }
        switch routeStatus {
        case .disabled: return "Route recording was off. Enable Record trip routes in CarPal Settings before your next drive."
        case .permissionNeeded: return "Location access was unavailable. Allow CarPal to use Precise Location while in use."
        case .collecting: return "No usable GPS points were saved. Check Precise Location and start your next drive with CarPal open."
        case nil: return "No GPS points were saved. Check Record trip routes in CarPal Settings and iPhone location permissions."
        }
    }

    mutating func appendLocation(_ fix: CLLocation, now: Date, duringPause: Bool = false) {
        guard !finished, !simulated, (!interrupted || phone != nil || duringPause), fix.timestamp >= start else { return }
        // Buffered background fixes may still be valid historical route points.
        guard (0...180).contains(now.timeIntervalSince(fix.timestamp)) else {
            diagnostics?.stale += 1
            return
        }
        guard (0...50).contains(fix.horizontalAccuracy),
              CLLocationCoordinate2DIsValid(fix.coordinate) else {
            diagnostics?.inaccurate += 1
            return
        }
        if let previous = route?.last {
            // Retain an already-delivered stationary fix even inside the
            // distance filter, at most once per 10 s at the same location.
            let stationary = last.speed == 0 && (last.rpm ?? 0) > 0
                && abs(fix.timestamp.timeIntervalSince(last.time)) <= 5
                && fix.timestamp.timeIntervalSince(previous.time) >= 10
            guard fix.timestamp > previous.time,
                  stationary || fix.distance(from: CLLocation(latitude: previous.latitude, longitude: previous.longitude)) >= 10 else {
                diagnostics?.filtered += 1
                return
            }
        }
        if route == nil { route = [] }
        if route?.count == 6000 {
            route = route?.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
        }
        let offset = Int(fix.timestamp.timeIntervalSince(start))
        if var log = diagnostics {
            log.firstFixSecond = log.firstFixSecond ?? offset
            log.longestGapSeconds = max(log.longestGapSeconds, offset - (log.lastFixSecond ?? 0))
            log.lastFixSecond = offset
            diagnostics = log
        }
        route?.append(RoutePoint(time: fix.timestamp, latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude))
    }
}

@MainActor
@Observable
final class TripGPS: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var receive: ((CLLocation) -> Void)?
    var failure: ((Int) -> Void)?
    private(set) var preciseAccess = false
    var accessLabel: String {
        switch permission {
        case .authorizedAlways: return "Always"
        case .authorizedWhenInUse: return "While Using"
        case .notDetermined: return "Not requested"
        default: return "Unavailable"
        }
    }
    private let motion = CMMotionActivityManager()
    private var detecting = false
    private var significant = false
    private(set) var activity = TravelActivity.stationary
    private var tracking = false
    private var requested = false
    private(set) var permission: CLAuthorizationStatus = .notDetermined

    var routeStatus: Trip.RouteStatus {
        permission == .authorizedWhenInUse || permission == .authorizedAlways ? .collecting : .permissionNeeded
    }

    override init() {
        super.init()
        permission = manager.authorizationStatus
        preciseAccess = manager.accuracyAuthorization == .fullAccuracy
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 12
        manager.showsBackgroundLocationIndicator = true
    }

    func requestBackground() { manager.requestAlwaysAuthorization() }

    func configure(enabled: Bool, active: Bool, detect: Bool = false) {
        if detecting != detect {
            detecting = detect
            if detect && CMMotionActivityManager.isActivityAvailable() {
                motion.startActivityUpdates(to: .main) { [weak self] event in
                    guard let event, event.confidence != .low else { return }
                    let kind: TravelActivity = event.automotive ? .automotive :
                        event.walking ? .walking : event.stationary ? .stationary : .other
                    Task { @MainActor in
                        guard let self, self.detecting else { return }
                        self.activity = kind
                        self.update()
                    }
                }
            } else {
                motion.stopActivityUpdates()
                activity = .stationary
            }
        }
        requested = enabled && active
        if (detect || enabled) && permission == .notDetermined { manager.requestWhenInUseAuthorization() }
        update()
    }

    private func update() {
        let allowed = permission == .authorizedWhenInUse || permission == .authorizedAlways
        let wake = detecting && permission == .authorizedAlways && CLLocationManager.significantLocationChangeMonitoringAvailable()
        if wake != significant {
            significant = wake
            if wake { manager.startMonitoringSignificantLocationChanges() }
            else { manager.stopMonitoringSignificantLocationChanges() }
        }
        let precise = requested || activity == .automotive
        manager.desiredAccuracy = precise ? kCLLocationAccuracyBest : kCLLocationAccuracyHundredMeters
        manager.distanceFilter = detecting ? (precise ? kCLDistanceFilterNone : 75) : 12
        manager.pausesLocationUpdatesAutomatically = !(detecting || requested)
        let needed = (detecting || requested) && allowed
        guard needed != tracking else { return }
        tracking = needed
        manager.allowsBackgroundLocationUpdates = needed
        if needed { manager.startUpdatingLocation() } else { manager.stopUpdatingLocation() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let code = (error as NSError).code
        Task { @MainActor in self.failure?(code) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.permission = self.manager.authorizationStatus
            self.preciseAccess = self.manager.accuracyAuthorization == .fullAccuracy
            self.update()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard self.tracking else { return }
            for fix in locations { self.receive?(fix) }
        }
    }
}

extension RoutePoint {
    static func segments(_ points: [RoutePoint]) -> [[RoutePoint]] {
        var groups = [[RoutePoint]]()
        for point in points {
            if let last = groups.last?.last, point.time.timeIntervalSince(last.time) <= 45 {
                groups[groups.count - 1].append(point)
            } else { groups.append([point]) }
        }
        return groups
    }
}

struct TripRouteMap: View {
    let points: [RoutePoint]
    var events: [DrivingHabits.Event] = []
    let preview: Bool
    let resolve: (DrivingHabits.Event) -> DrivingHabits.Event
    @State private var focused: Date?
    @State private var camera: MapCameraPosition = .automatic
    private func focus(_ event: DrivingHabits.Event, at point: RoutePoint) {
        focused = event.time
        camera = .region(MKCoordinateRegion(center: point.coordinate,
                                             latitudinalMeters: 180, longitudinalMeters: 180))
    }

    @MapContentBuilder
    private func endpoint(_ title: String, at point: RoutePoint, color: Color, shared: Bool) -> some MapContent {
        if shared {
            Annotation(title, coordinate: point.coordinate, anchor: .bottom) {
                Image(systemName: "mappin.circle.fill").font(.title)
                    .symbolRenderingMode(.palette).foregroundStyle(.white, color)
                    .padding(.bottom, 10).allowsHitTesting(false).accessibilityLabel(title)
            }.annotationTitles(.hidden)
        } else {
            Marker(title, coordinate: point.coordinate).tint(color)
        }
    }

    private func chip(_ event: DrivingHabits.Event, missingGPS: Bool = false) -> some View {
        let time = event.displayTime.formatted(date: .omitted, time: .standard)
        return Label(missingGPS ? time + " · No GPS" : time, systemImage: event.kind.icon)
            .font(.subheadline).padding(.horizontal, 10).frame(minHeight: 44)
            .background(CarPalColor.accent.opacity(focused == event.time ? 0.25 : 0.08), in: Capsule())
    }

    var body: some View {
        let locations = events.map { $0.location(in: points) }
        let mapped = locations.compactMap { $0 }
        let selectedPoint = events.firstIndex { $0.time == focused }.flatMap { locations[$0]?.point }
        VStack(alignment: .leading) {
            HStack {
                Text("Trip route").font(.headline)
                if mapped.contains(where: { $0.estimated }) {
                    Text("Estimated stops").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                let summary = events.isEmpty ? "" : "\n\n\(mapped.count) of \(events.count) events have locations. Tap a dot to zoom in, then tap the icon for details. Tap a time to see an event without GPS."
                CarPalInfo(title: "About the route", message: "The pins show the first and last recorded locations. Gaps can occur. Nearby locations may help estimate where you stopped." + summary)
            }
            Map(position: $camera, interactionModes: .all) {
                ForEach(RoutePoint.segments(points), id: \.first?.time) { segment in
                    if segment.count > 1 {
                        MapPolyline(coordinates: segment.map(\.coordinate)).stroke(.blue, lineWidth: 5)
                    }
                }
                ForEach(events.indices, id: \.self) { index in
                    let event = events[index]
                    if let location = locations[index], event.time == focused || selectedPoint?.time != location.point.time {
                        let point = location.point
                        let selected = focused == event.time
                        Annotation(event.kind.rawValue, coordinate: point.coordinate, anchor: .center) {
                            Group {
                                if selected {
                                    EventTooltipButton(event: event, preview: preview, resolve: resolve) {
                                        Image(systemName: event.kind.icon).font(.title3.bold())
                                            .foregroundStyle(.black).padding(4).background(.yellow, in: Circle())
                                            .frame(width: 44, height: 44).contentShape(Rectangle())
                                    }.accessibilityIdentifier("trip.eventPin")
                                } else {
                                    Button { focus(event, at: point) } label: {
                                        Circle().fill(.yellow).frame(width: 11, height: 11)
                                            .overlay(Circle().stroke(.black, lineWidth: 1.5))
                                            .frame(width: 44, height: 44).contentShape(Rectangle())
                                    }.accessibilityIdentifier("trip.eventDot")
                                }
                            }.buttonStyle(.plain)
                                .accessibilityLabel(event.kind.rawValue + " " + event.displayTime.formatted(date: .omitted, time: .standard))
                        }.annotationTitles(.hidden)
                    }
                }
                if focused == nil, let first = points.first, let last = points.last {
                    endpoint("First fix", at: first, color: .green, shared: mapped.contains { $0.point.time == first.time })
                    endpoint("Last fix", at: last, color: .red, shared: mapped.contains { $0.point.time == last.time })
                }
            }.frame(height: 230).clipShape(RoundedRectangle(cornerRadius: 18))
            .onMapCameraChange(frequency: .onEnd) { context in
                if focused != nil && camera.positionedByUser && context.region.span.latitudeDelta > 0.004 {
                    focused = nil
                }
            }
            .accessibilityIdentifier("trip.routeMap")
            .overlay(alignment: .bottomTrailing) {
                if camera.positionedByUser || focused != nil {
                    Button { withAnimation { focused = nil; camera = .automatic } } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .frame(width: 44, height: 44).background(.regularMaterial, in: Circle())
                    }
                    .accessibilityLabel("Fit route")
                    .padding(10)
                }
            }
            .onChange(of: events.map(\.time)) { _, _ in
                focused = nil
                camera = .automatic
            }
            if !events.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(events.indices, id: \.self) { index in
                            let event = events[index]
                            if let location = locations[index] {
                                Button { focus(event, at: location.point) } label: {
                                    chip(event)
                                }
                                .accessibilityLabel(event.kind.rawValue + " " + event.displayTime.formatted(date: .omitted, time: .standard))
                                .accessibilityIdentifier("trip.focusEvent")
                                .accessibilityAddTraits(focused == event.time ? .isSelected : [])
                            } else {
                                EventTooltipButton(event: event, preview: preview, resolve: resolve) {
                                    chip(event, missingGPS: true)
                                }.accessibilityIdentifier("trip.unmappedEvent")
                            }
                        }
                    }
                }
            }
        }
    }
}
