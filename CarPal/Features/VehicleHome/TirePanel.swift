import SwiftUI

enum TirePosition: String, CaseIterable, Identifiable {
    case frontLeft = "FrontLeft", frontRight = "FrontRight"
    case rearLeft = "RearLeft", rearRight = "RearRight"
    var id: Self { self }
    var title: String {
        switch self {
        case .frontLeft: "Front left"
        case .frontRight: "Front right"
        case .rearLeft: "Rear left"
        case .rearRight: "Rear right"
        }
    }

    var demoPSI: Int {
        switch self {
        case .frontLeft: 23
        case .frontRight: 33
        case .rearLeft: 32
        case .rearRight: 34
        }
    }
    // Fictional threshold for the fixture only.
    var isLow: Bool { demoPSI < 28 }
}

struct TirePanel: View {
    @Binding var wheel: TirePosition
    let demo: Bool
    let time: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(demo ? "TPMS DEMO · SIMULATED" : "TPMS unavailable")
                .font(.caption.bold()).tracking(1).foregroundStyle(CarPalColor.accent)
            Text(wheel.title + " tire").font(.title2.bold())
            if demo {
                Text(wheel.isLow ? "Low pressure" : "Within demo range")
                    .foregroundStyle(wheel.isLow ? CarPalColor.warning : .primary)
                Text("Sample generated \(time.formatted()) · No vehicle sensor data")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("This profile cannot read tire pressure from the vehicle.")
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(TirePosition.allCases) { position in
                    Button {
                        wheel = position
                    } label: {
                        VStack(spacing: 5) {
                            Text(position.title).font(.subheadline)
                            Text(demo ? "\(position.demoPSI) psi" : "—")
                                .font(.title2.bold().monospacedDigit())
                        }.frame(maxWidth: .infinity).padding(.vertical, 10)
                            .foregroundStyle(demo && position.isLow ? CarPalColor.warning : CarPalColor.ink)
                            .background(CarPalColor.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(position == wheel ? CarPalColor.accent : .clear))
                    }.buttonStyle(.plain).accessibilityAddTraits(position == wheel ? .isSelected : [])
                }
            }
            Text("Left and right are shown from the driver’s seat.").font(.caption).foregroundStyle(.secondary)
            Divider()
            Text("Check the driver’s door label for cold pressure and tire size. Tread depth requires a separate measurement.")
                .font(.subheadline)
        }
    }
}
