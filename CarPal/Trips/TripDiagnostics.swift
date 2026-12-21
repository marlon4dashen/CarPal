import Foundation
import SwiftUI

// Persist counts only. Never serialize a Trip, location, vehicle identifier or free-form
// provider message into the diagnostic attachment.
struct TripDiagnostics: Codable {
    var recorder = "route-2"
    var fixes = 0
    var backgroundFixes = 0
    var stale = 0
    var inaccurate = 0
    var invalidSpeed = 0
    var filtered = 0
    var failures = 0
    var lastLocationError: Int?
    var authorization = "unknown"
    var precise = false
    var phoneDetection = false
    var routeEnabled = false
    var fuelRateAdvertised: Bool?
    var airflowAdvertised: Bool?
    var adapterGaps = 0
    // Optional for reports created before background sweep counters were added.
    var firstOBDSecond: Int?
    var backgroundOBDSweeps: Int?
    var foregroundOBDSweeps: Int?

    // Spacing between accepted vehicle readings, independent of adapter callbacks.
    var lastOBDSecond: Int?
    var longestOBDGapSeconds: TimeInterval?
    var gapStartSecond: Int?
    var gapEndSecond: Int?
    var obdGapCount: Int?

    mutating func recordSweep(at offset: TimeInterval, background: Bool?, interval: TimeInterval? = nil) {
        let second = max(0, Int(offset))
        if let previous = lastOBDSecond, let interval, interval > 0 {
            if interval > (longestOBDGapSeconds ?? 0) {
                longestOBDGapSeconds = interval
                gapStartSecond = previous
                gapEndSecond = second
            }
            if interval > Trip.sampleWindow { obdGapCount = (obdGapCount ?? 0) + 1 }
        }
        if obdGapCount == nil { obdGapCount = 0 }
        if firstOBDSecond == nil { firstOBDSecond = second }
        lastOBDSecond = second
        guard let background else { return }
        if background { backgroundOBDSweeps = (backgroundOBDSweeps ?? 0) + 1 }
        else { foregroundOBDSweeps = (foregroundOBDSweeps ?? 0) + 1 }
    }
    var manualSessions = 0
    var firstFixSecond: Int?
    var lastFixSecond: Int?
    var longestGapSeconds = 0
}

struct TripDebugReport: Encodable {
    let capture: TripDiagnostics?
    let simulated: Bool
    let endReason: String
    let durationSeconds: Int
    let obdSpeedSeconds: Int
    let gpsSpeedSeconds: Int
    let routePoints: Int
    let routeStatus: String?
    let codeChecks: Int
    let warningCount: Int
    let sampleCounts: [String: Int]
    let lastOBDSpeed: Double?
    let lastRPM: Double?
    let lastOBDOffset: Int?
    let firstRouteOffset: Int?
    let lastRouteOffset: Int?

    init(_ trip: Trip) {
        capture = trip.diagnostics
        simulated = trip.simulated
        endReason = trip.endReason?.rawValue ?? "unknown"
        durationSeconds = Int(trip.duration)
        obdSpeedSeconds = Int(trip.observedSeconds)
        gpsSpeedSeconds = Int(trip.phone?.seconds ?? 0)
        routePoints = trip.route?.count ?? 0
        routeStatus = trip.routeStatus?.rawValue
        codeChecks = trip.codeChecks
        warningCount = trip.events.count
        sampleCounts = trip.stats.mapValues(\.count)
        lastOBDSpeed = trip.last.speed
        lastRPM = trip.last.rpm
        lastOBDOffset = trip.hasOBD ? Int(trip.last.time.timeIntervalSince(trip.start)) : nil
        firstRouteOffset = trip.route?.first.map { Int($0.time.timeIntervalSince(trip.start)) }
        lastRouteOffset = trip.route?.last.map { Int($0.time.timeIntervalSince(trip.start)) }
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

struct TripDebugExport: View {
    let trip: Trip
    var body: some View {
        DiagnosticExportButton(title: "Export trip diagnostics",
            caption: "Excludes your location and VIN.",
            filename: "CarPal-trip-diagnostics", help: "The file includes recording times, reading counts, and the last vehicle and engine speeds. It can help troubleshoot a missing trip or route.") { try TripDebugReport(trip).data() }
    }
}
