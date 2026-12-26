import SwiftData
import SwiftUI

struct GarageStatusView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var readings: [GarageReadings]
    @Query private var trips: [TripRecord]
    let mileage: String
    let simulated: Bool

    init(vehicle: UUID, simulated: Bool, mileage: String) {
        self.mileage = mileage
        self.simulated = simulated
        let key = GarageReadings.key(vehicle, simulated)
        _readings = Query(filter: #Predicate { $0.key == key })
        _trips = Query(filter: #Predicate {
            $0.vehicleID == vehicle && $0.simulated == simulated && $0.finished
        })
    }

    private var tank: (GarageSample, String)? {
        let car = readings.first?.tank
        let trip = trips.compactMap { $0.trip?.lastTank }
            .filter { $0.time <= .now }.max { $0.time < $1.time }
        if let trip, car.map({ $0.date < trip.time }) ?? true {
            return (GarageSample(value: trip.percent, date: trip.time), "Drive")
        }
        if let car { return (car, "Car") }
        return nil
    }

    private var manual: Double? {
        guard let value = Double(mileage.trimmingCharacters(in: .whitespacesAndNewlines)),
              value.isFinite, value >= 0 else { return nil }
        return value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    tankReading
                    Divider()
                    odometerReading
                }
            } else {
                HStack(alignment: .top, spacing: 16) {
                    tankReading
                    Divider()
                    odometerReading
                }
            }
            HStack(alignment: .center) {
                if simulated {
                    Text("Simulated readings").font(.caption)
                }
                Spacer()
                CarPalInfo(title: "About car readings", message: "Tank level and mileage come from your car when it shares them. Dates show when each reading was received. The values may have changed since then. The tank reading can rise after a drive, even without refueling. Manual mileage is the value you entered in your vehicle profile.")
            }
            .foregroundStyle(CarPalColor.secondaryInk)
        }
        .padding(12)
        .background(CarPalColor.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
    }

    private var tankReading: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("Tank level", systemImage: "fuelpump")
                .font(.subheadline).foregroundStyle(CarPalColor.secondaryInk)
            if let (sample, source) = tank {
                Text("About \(sample.value / 100, format: .percent.precision(.fractionLength(0)))")
                    .font(.title2.weight(.semibold))
                ProgressView(value: sample.value, total: 100)
                    .tint(CarPalColor.accent).accessibilityHidden(true)
                Text("\(source) · \(sample.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
            } else {
                Text("Unavailable").font(.headline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var odometerReading: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("Odometer", systemImage: "gauge.with.dots.needle.50percent")
                .font(.subheadline).foregroundStyle(CarPalColor.secondaryInk)
            if let sample = readings.first?.odometer {
                Text("\(sample.value.formatted(.number.precision(.fractionLength(0)))) km")
                    .font(.title2.weight(.semibold))
                Text("Car · \(sample.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                if readings.first?.odometerRegressed == true {
                    Text("New reading was lower. Check your dashboard.")
                        .font(.caption).foregroundStyle(CarPalColor.warning)
                }
            } else if let manual {
                Text("\(manual.formatted(.number.precision(.fractionLength(0)))) km")
                    .font(.title2.weight(.semibold))
                Text("Manually entered").font(.caption).foregroundStyle(CarPalColor.secondaryInk)
            } else {
                Text("Unavailable").font(.headline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
