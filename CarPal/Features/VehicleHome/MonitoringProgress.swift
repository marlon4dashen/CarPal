import SwiftUI

struct MonitoringProgress: View {
    let state: MonitoringReadiness
    let simulated: Bool
    let open: () -> Void
    let settings: () -> Void
    @State private var selection: MonitoringStage?

    var body: some View {
        VStack(spacing: 8) {
            Button(action: open) {
                HStack {
                    Image(systemName: state.symbol)
                    Text(state.rawValue).font(.headline)
                    Spacer()
                    if simulated && state != .demo { Text("DEMO").font(.caption2.bold()) }
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
                .foregroundStyle(state.color)
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Monitoring status")
            .accessibilityValue(state.rawValue)
            .accessibilityIdentifier("monitor.open")
            HStack(alignment: .top, spacing: 0) {
                ForEach(MonitoringStage.allCases) { stage in
                    checkpoint(stage)
                }
            }
            if state.stage == .setup || state.stage == .partial {
                Divider()
                Button(action: settings) {
                    Label(state == .adapter ? "Set up phone tracking in Settings" :
                          state == .limited ? "Review monitoring in Settings" : "Set up OBD-II in Settings",
                          systemImage: "gearshape")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CarPalColor.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }.accessibilityIdentifier("monitor.settings")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 14)
        .background(CarPalColor.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(CarPalColor.hairline))
    }

    private func checkpoint(_ stage: MonitoringStage) -> some View {
        let active = stage == state.stage
        let passed = state.stage == .full && stage != .full || state.stage == .partial && stage == .setup
        let muted = CarPalColor.secondaryInk.opacity(0.24)
        let detail = stage.explanation(for: state)
        return Button { selection = stage } label: {
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    Rectangle().fill(stage == .setup ? .clear : active || passed ? state.color : muted)
                    ZStack {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(active ? stage.color : passed ? state.color.opacity(0.18) : muted)
                            .frame(width: 26, height: 26)
                        if active {
                            RoundedRectangle(cornerRadius: 12).stroke(stage.color.opacity(0.4), lineWidth: 2)
                                .frame(width: 34, height: 34)
                        }
                        Image(systemName: active ? (stage == .setup ? "exclamationmark" : stage == .full ? "checkmark" : "circle.fill") : passed ? "checkmark" : "circle")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(active ? CarPalColor.onAccent : passed ? state.color : CarPalColor.secondaryInk)
                    }.frame(width: 38, height: 36)
                    Rectangle().fill(stage == .full ? .clear : passed ? state.color : muted)
                }.frame(height: 2).frame(height: 36)
                Text(stage.rawValue).font(.caption.weight(active ? .bold : .medium))
                    .foregroundStyle(active ? stage.color : CarPalColor.secondaryInk)
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .accessibilityLabel(stage.rawValue + " monitoring")
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint("Explains this stage")
        .accessibilityIdentifier("monitor." + stage.rawValue)
        .popover(isPresented: Binding(get: { selection == stage }, set: { if !$0 { selection = nil } })) {
            VStack(alignment: .leading, spacing: 8) {
                Text(detail.0).font(.headline).foregroundStyle(stage.color)
                Text(detail.1).font(.subheadline)
            }
            .frame(idealWidth: 250, maxWidth: 260, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(18)
            .presentationCompactAdaptation(.popover)
        }
    }
}
