import Foundation
import Observation

enum DiagnosticToolLoadState<Value: Sendable>: Sendable {
    case idle
    case loading
    case loaded(Value)
    case failed(DiagnosticToolFailure)

    var isLoading: Bool {
        if case .loading = self { true } else { false }
    }
}

@MainActor
@Observable
final class TroubleCodesToolModel {
    private let reader: any TroubleCodeReading
    private(set) var state: DiagnosticToolLoadState<TroubleCodeReport> = .idle

    init(reader: any TroubleCodeReading) {
        self.reader = reader
    }

    func load() async {
        guard !state.isLoading else { return }
        state = .loading
        do {
            state = .loaded(try await reader.readTroubleCodes())
        } catch {
            state = .failed(Self.failure(for: error))
        }
    }

    private static func failure(for error: Error) -> DiagnosticToolFailure {
        DiagnosticToolFailureMapper.map(error)
    }
}

@MainActor
@Observable
final class ReadinessToolModel {
    private let reader: any ReadinessReading
    private(set) var state: DiagnosticToolLoadState<ReadinessReport> = .idle

    init(reader: any ReadinessReading) {
        self.reader = reader
    }

    func load() async {
        guard !state.isLoading else { return }
        state = .loading
        do {
            state = .loaded(try await reader.readReadiness())
        } catch {
            state = .failed(DiagnosticToolFailureMapper.map(error))
        }
    }
}

@MainActor
@Observable
final class FreezeFrameToolModel {
    private let reader: any FreezeFrameReading
    private(set) var state: DiagnosticToolLoadState<FreezeFrameReport> = .idle

    init(reader: any FreezeFrameReading) { self.reader = reader }

    func load() async {
        guard !state.isLoading else { return }
        state = .loading
        do {
            state = .loaded(try await reader.readFreezeFrame())
        } catch {
            state = .failed(DiagnosticToolFailureMapper.map(error))
        }
    }
}

@MainActor
@Observable
final class Mode06ToolModel {
    private let reader: any Mode06Reading
    private(set) var state: DiagnosticToolLoadState<Mode06Report> = .idle

    init(reader: any Mode06Reading) { self.reader = reader }

    func load() async {
        guard !state.isLoading else { return }
        state = .loading
        do {
            state = .loaded(try await reader.readMode06())
        } catch {
            state = .failed(DiagnosticToolFailureMapper.map(error))
        }
    }
}

@MainActor
@Observable
final class LiveDataToolModel {
    private let reader: any LiveDataReading
    private(set) var state: DiagnosticToolLoadState<LiveDataManifest> = .idle
    private(set) var samples: [LiveDataSample] = []
    private(set) var isSampling = false
    var selectedSignalID: String?
    @ObservationIgnored private var samplingTask: Task<Void, Never>?

    init(reader: any LiveDataReading) { self.reader = reader }

    var selectedSignal: LiveDataSignal? {
        guard case let .loaded(manifest) = state else { return nil }
        return manifest.signals.first { $0.id == selectedSignalID }
    }

    func load() async {
        guard !state.isLoading else { return }
        stopSampling()
        state = .loading
        do {
            let manifest = try await reader.readLiveDataManifest()
            state = .loaded(manifest)
            selectedSignalID = manifest.signals.first?.id
            startSampling()
        } catch {
            state = .failed(DiagnosticToolFailureMapper.map(error))
        }
    }

    func selectSignal(_ id: String) {
        guard selectedSignalID != id else { return }
        selectedSignalID = id
        samples = []
        startSampling()
    }

    func startSampling() {
        samplingTask?.cancel()
        guard let signal = selectedSignal else {
            isSampling = false
            return
        }
        isSampling = true
        samples = []
        samplingTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                do {
                    let sample = try await reader.readLiveDataSample(for: signal)
                    guard !Task.isCancelled, selectedSignalID == signal.id else { return }
                    samples.append(sample)
                    if samples.count > 60 { samples.removeFirst(samples.count - 60) }
                    try await Task.sleep(for: .milliseconds(signal.pollIntervalMs))
                } catch is CancellationError {
                    return
                } catch {
                    isSampling = false
                    state = .failed(DiagnosticToolFailureMapper.map(error))
                    return
                }
            }
        }
    }

    func stopSampling() {
        samplingTask?.cancel()
        samplingTask = nil
        isSampling = false
    }
}

private enum DiagnosticToolFailureMapper {
    static func map(_ error: Error) -> DiagnosticToolFailure {
        if error is CancellationError { return .cancelled }
        if let capabilityError = error as? DiagnosticCapabilityError {
            return switch capabilityError {
            case .unsupported: .unsupported
            case .malformedResponse: .invalidVehicleResponse
            }
        }
        if error is LocalDiagnosticCatalogError { return .catalogUnavailable }
        if let transportError = error as? OBDTransportError {
            return switch transportError {
            case .bluetoothUnavailable, .adapterNotFound, .serialChannelUnavailable,
                    .notificationsUnavailable:
                .adapterUnavailable
            case .connectionFailed:
                .connectionLost
            case .commandTimedOut:
                .timedOut
            case .invalidResponse:
                .invalidVehicleResponse
            case .adapterRejectedCommand:
                .unsupported
            }
        }
        return .unknown
    }
}
