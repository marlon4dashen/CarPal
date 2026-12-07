import SwiftUI

struct ScanResultView: View {
    let result: ScanResult
    let onPrimaryAction: () -> Void
    let onHome: () -> Void

    var body: some View {
        ZStack {
            CarPalCanvas()
            ScrollView {
                VStack(spacing: CarPalSpacing.medium) {
                    summaryCard
                    if let assessment = result.quickAssessment {
                        contextCard(assessment)
                    }
                    if !result.findings.isEmpty {
                        findingsCard
                    }
                    evidenceCard
                    if !result.unavailableData.isEmpty {
                        limitationsCard
                    }
                    if result.action == .scanAgain {
                        Button("Try another Quick Scan", action: onPrimaryAction)
                            .buttonStyle(CarPalPrimaryButtonStyle())
                    }
                    Button("Back to vehicle", action: onHome)
                        .buttonStyle(CarPalQuietButtonStyle())
                }
                .padding(CarPalSpacing.medium)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(CarPalColor.ink)
        .navigationTitle(result.quickAssessment == nil ? "Earlier Scan" : "Quick Assessment")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: CarPalSpacing.medium) {
            Text(result.displayStatus)
                .font(.carPalTitle)
                .accessibilityIdentifier("quickAssessment.status")
            Text(result.summary)
                .font(.carPalBody)
                .foregroundStyle(.white.opacity(0.90))
            if let reason = result.blockingReason {
                Label(reason, systemImage: "info.circle")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.90))
            }
            Divider().overlay(.white.opacity(0.3))
            VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                Text("NEXT ACTION")
                    .font(.carPalEyebrow)
                    .foregroundStyle(.white.opacity(0.8))
                Text(result.action.title)
                    .font(.carPalSection)
            }
        }
        .foregroundStyle(.white)
        .padding(CarPalSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CarPalColor.petrol.gradient, in: RoundedRectangle(cornerRadius: CarPalRadius.hero))
    }

    private func contextCard(_ assessment: QuickAssessmentDetails) -> some View {
        CarPalCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CarPalSpacing.medium) {
                    confidence(assessment)
                    context(assessment)
                }
                VStack(alignment: .leading, spacing: CarPalSpacing.small) {
                    confidence(assessment)
                    context(assessment)
                }
            }
            Text(result.whyItMatters)
                .font(.subheadline)
                .foregroundStyle(CarPalColor.secondaryInk)
                .padding(.top, CarPalSpacing.small)
            if result.status != .good {
                Text("This snapshot covers OBD-accessible powertrain and emissions data.")
                    .font(.caption)
                    .foregroundStyle(CarPalColor.secondaryInk)
                    .padding(.top, CarPalSpacing.xSmall)
            }
        }
    }

    private func confidence(_ assessment: QuickAssessmentDetails) -> some View {
        CarPalMetric(label: "Confidence", value: assessment.confidence.rawValue, systemImage: "checkmark.shield")
    }

    private func context(_ assessment: QuickAssessmentDetails) -> some View {
        CarPalMetric(label: "Operating context", value: assessment.context.rawValue, systemImage: "gauge.with.dots.needle.33percent")
    }

    private var findingsCard: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: CarPalSpacing.medium) {
                Text("Findings").font(.carPalSection)
                ForEach(result.findings) { finding in
                    VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                        Text(finding.title).font(.carPalBody.weight(.bold))
                        Text(finding.detail).font(.carPalBody)
                        Text(finding.whyItMatters)
                            .font(.subheadline)
                        Text(finding.technicalDetail)
                            .font(.subheadline)
                            .foregroundStyle(CarPalColor.secondaryInk)
                    }
                }
            }
        }
    }

    private var evidenceCard: some View {
        CarPalCard {
            DisclosureGroup("Scan evidence") {
                VStack(alignment: .leading, spacing: CarPalSpacing.small) {
                    if let assessment = result.quickAssessment {
                        ForEach(assessment.evidence) { item in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title).font(.subheadline.weight(.semibold))
                                Text(item.detail).font(.subheadline)
                            }
                        }
                        Text("Policy \(assessment.policyVersion)")
                            .font(.caption)
                            .foregroundStyle(CarPalColor.secondaryInk)
                    } else {
                        Text(result.technicalSummary).font(.subheadline)
                    }
                    Text(result.scannedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(CarPalColor.secondaryInk)
                }
                .padding(.top, CarPalSpacing.small)
            }
            .font(.carPalBody.weight(.bold))
            .tint(CarPalColor.accent)
        }
    }

    private var limitationsCard: some View {
        CarPalCard {
            VStack(alignment: .leading, spacing: CarPalSpacing.small) {
                Text("Limitations").font(.carPalSection)
                ForEach(Array(result.unavailableData.enumerated()), id: \.offset) { _, limitation in
                    Label(limitation, systemImage: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(CarPalColor.secondaryInk)
                }
            }
        }
    }
}
