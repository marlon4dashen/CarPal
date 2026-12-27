import Foundation

/// A contiguous run of observed, stationary engine operation before the trip.
/// This accumulator never contributes to the trip or weekly fuel integral.
struct DepartureEvidence: Codable {
    let version: Int
    let firstObservedAt: Date
    let firstEngineRuntimeSeconds: Int
    let firstCoolantCelsius: Double?
    private var lastRuntime: Int
    private var last: TripFrame
    private(set) var fuel: FuelTotals?
    var lastObservedAt: Date { last.time }
    var seconds: Double { last.time.timeIntervalSince(firstObservedAt) }

    init?(frame: TripFrame, runtime: Int) {
        guard Self.valid(frame, runtime) else { return nil }
        version = 1
        firstObservedAt = frame.time
        firstEngineRuntimeSeconds = runtime
        firstCoolantCelsius = frame.values["coolantTemperature"].flatMap { (-40...215).contains($0) ? $0 : nil }
        lastRuntime = runtime
        last = frame
    }

    private static func valid(_ frame: TripFrame, _ runtime: Int) -> Bool {
        frame.speed == 0 && (frame.rpm ?? 0) > 0 && (0..<65535).contains(runtime)
    }

    mutating func append(_ frame: TripFrame, runtime: Int) -> Bool {
        let dt = frame.time.timeIntervalSince(last.time)
        guard Self.valid(frame, runtime), dt > 0, dt <= 10, runtime > lastRuntime,
              abs(Double(runtime - lastRuntime) - dt) <= 3,
              abs(Double(runtime - firstEngineRuntimeSeconds) - frame.time.timeIntervalSince(firstObservedAt)) <= 4
        else { return false }
        FuelTotals.integrate(previous: last, current: frame, interrupted: false, into: &fuel)
        last = frame
        lastRuntime = runtime
        return true
    }
}
