import Charts
import SwiftUI

struct FreezeFrameView: View {
    @State private var model: FreezeFrameToolModel

    init(reader: any FreezeFrameReading) {
        _model = State(initialValue: FreezeFrameToolModel(reader: reader))
    }

    var body: some View {
        DiagnosticToolPage(title: "Freeze Frame") {
            switch model.state {
            case .idle, .loading:
                loadingCard("Retrieving captured conditions")
            case let .loaded(report):
                CarPalCard {
                    Text("FAULT SNAPSHOT").font(.carPalEyebrow).foregroundStyle(CarPalColor.secondaryInk)
                    Text(report.associatedDTC ?? "No associated code reported")
                        .font(.carPalSection).padding(.top, CarPalSpacing.xSmall)
                    Text("Values were captured by the vehicle when the fault was stored.")
                        .font(.carPalBody).foregroundStyle(CarPalColor.secondaryInk)
                        .padding(.top, CarPalSpacing.xSmall)
                }
                CarPalCard {
                    ForEach(Array(report.values.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider() }
                        HStack {
                            Text(item.name).font(.carPalBody.weight(.semibold))
                            Spacer()
                            Text(item.value, format: .number.precision(.fractionLength(item.precision)))
                                .font(.carPalMetric)
                            Text(item.unit).font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                        }.padding(.vertical, CarPalSpacing.small)
                    }
                }
            case let .failed(failure):
                failureCard(failure) { Task { await model.load() } }
            }
        }
        .task { await model.load() }
    }
}

struct LiveDataView: View {
    @State private var model: LiveDataToolModel

    init(reader: any LiveDataReading) {
        _model = State(initialValue: LiveDataToolModel(reader: reader))
    }

    var body: some View {
        DiagnosticToolPage(title: "Live Data") {
            switch model.state {
            case .idle, .loading:
                loadingCard("Building supported signal list")
            case let .loaded(manifest):
                if manifest.signals.isEmpty {
                    CarPalCard {
                        Label("No graphable signals", systemImage: "waveform.slash")
                            .font(.carPalSection)
                        Text(manifest.limitations.first ?? "The vehicle did not report a supported live-data PID.")
                            .font(.carPalBody).foregroundStyle(CarPalColor.secondaryInk)
                            .padding(.top, CarPalSpacing.small)
                    }
                } else {
                    signalBrowser(manifest)
                    graphCard
                }
            case let .failed(failure):
                failureCard(failure) { Task { await model.load() } }
            }
        }
        .task { await model.load() }
        .onDisappear { model.stopSampling() }
    }

    private func signalBrowser(_ manifest: LiveDataManifest) -> some View {
        CarPalCard {
            Text("SUPPORTED PIDS").font(.carPalEyebrow).foregroundStyle(CarPalColor.secondaryInk)
            Picker("Signal", selection: Binding(
                get: { model.selectedSignalID ?? manifest.signals[0].id },
                set: { model.selectSignal($0) }
            )) {
                ForEach(manifest.signals) { signal in
                    Text("\(signal.name) · 01 \(signal.pid)").tag(signal.id)
                }
            }
            .pickerStyle(.menu)
            .tint(CarPalColor.accent)
            Text("Manifest \(manifest.catalogVersion) · \(manifest.signals.count) safe decoders")
                .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
        }
    }

    private var graphCard: some View {
        CarPalCard {
            if let signal = model.selectedSignal {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(signal.name).font(.carPalSection)
                        Text(model.isSampling ? "Sampling vehicle" : "Sampling stopped")
                            .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                    }
                    Spacer()
                    if let latest = model.samples.last {
                        Text(latest.value, format: .number.precision(.fractionLength(signal.precision)))
                            .font(.carPalMetric)
                        Text(signal.unit).font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                    }
                }
                Chart(model.samples) { sample in
                    LineMark(x: .value("Time", sample.recordedAt), y: .value(signal.name, sample.value))
                        .foregroundStyle(CarPalColor.accent)
                    AreaMark(x: .value("Time", sample.recordedAt), y: .value(signal.name, sample.value))
                        .foregroundStyle(CarPalColor.accent.opacity(0.12))
                }
                .chartXAxis(.hidden)
                .frame(height: 220)
                .padding(.top, CarPalSpacing.medium)
            }
        }
    }
}

struct Mode06View: View {
    @State private var model: Mode06ToolModel

    init(reader: any Mode06Reading) {
        _model = State(initialValue: Mode06ToolModel(reader: reader))
    }

    var body: some View {
        DiagnosticToolPage(title: "ECU Self-Tests") {
            switch model.state {
            case .idle, .loading:
                loadingCard("Reading Mode 06 monitor results")
            case let .loaded(report):
                CarPalCard {
                    Text("MODE 06 RESULTS").font(.carPalEyebrow).foregroundStyle(CarPalColor.secondaryInk)
                    Text("\(report.results.count) test record\(report.results.count == 1 ? "" : "s")")
                        .font(.carPalSection).padding(.top, CarPalSpacing.xSmall)
                    Text("Unknown ECU-specific tests are shown without an inferred pass/fail result.")
                        .font(.carPalBody).foregroundStyle(CarPalColor.secondaryInk)
                        .padding(.top, CarPalSpacing.xSmall)
                }
                ForEach(report.results) { result in mode06Card(result) }
            case let .failed(failure):
                failureCard(failure) { Task { await model.load() } }
            }
        }
        .task { await model.load() }
    }

    private func mode06Card(_ result: Mode06TestResult) -> some View {
        CarPalCard {
            HStack {
                VStack(alignment: .leading, spacing: CarPalSpacing.xSmall) {
                    Text(result.name ?? "Uncatalogued ECU test").font(.carPalBody.weight(.bold))
                    Text("MID \(result.monitorID) · TID \(result.testID) · UASID \(result.unitAndScalingID)")
                        .font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                }
                Spacer()
                CarPalStatusPill(
                    title: result.status == .pass ? "PASS" : result.status == .fail ? "CHECK" : "UNKNOWN",
                    systemImage: result.status == .pass ? "checkmark.circle.fill" : "questionmark.circle.fill",
                    tint: result.status == .pass ? CarPalColor.petrol : CarPalColor.warning
                )
            }
            if let value = result.value, let minimum = result.minimum, let maximum = result.maximum {
                Text("Value \(value.formatted()) · range \(minimum.formatted())–\(maximum.formatted()) \(result.unit ?? "")")
                    .font(.carPalBody).padding(.top, CarPalSpacing.small)
            }
            if let limitation = result.limitation {
                Text(limitation).font(.caption).foregroundStyle(CarPalColor.secondaryInk)
                    .padding(.top, CarPalSpacing.small)
            }
        }
    }
}

private struct DiagnosticToolPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            CarPalCanvas()
            ScrollView {
                VStack(spacing: CarPalSpacing.medium) { content }
                    .padding(CarPalSpacing.medium)
            }
        }
        .foregroundStyle(CarPalColor.ink)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func loadingCard(_ title: String) -> some View {
    CarPalCard {
        HStack(spacing: CarPalSpacing.medium) {
            ProgressView().tint(CarPalColor.accent)
            Text(title).font(.carPalBody.weight(.bold))
        }
    }
}

private func failureCard(_ failure: DiagnosticToolFailure, retry: @escaping () -> Void) -> some View {
    CarPalCard {
        Label(failure.title, systemImage: "exclamationmark.triangle.fill")
            .font(.carPalSection).foregroundStyle(CarPalColor.warning)
        Text(failure.guidance).font(.carPalBody).foregroundStyle(CarPalColor.secondaryInk)
            .padding(.top, CarPalSpacing.small)
        Button("Try again", action: retry).buttonStyle(CarPalPrimaryButtonStyle())
            .padding(.top, CarPalSpacing.medium)
    }
}
