import Testing
@testable import CarPal

@MainActor
struct DiagnosticToolModelTests {
    @Test
    func troubleCodeModelPublishesTypedReport() async {
        let report = TroubleCodeReport(
            confirmed: [DiagnosticTroubleCode(code: "P0171", summary: "Lean")]
        )
        let model = TroubleCodesToolModel(reader: TroubleCodeStub(result: .success(report)))

        await model.load()

        guard case let .loaded(loaded) = model.state else {
            Issue.record("Expected a loaded trouble-code report")
            return
        }
        #expect(loaded == report)
    }

    @Test
    func readinessModelMapsUnsupportedCapabilityToTypedFailure() async {
        let model = ReadinessToolModel(
            reader: ReadinessStub(result: .failure(DiagnosticCapabilityError.unsupported))
        )

        await model.load()

        guard case let .failed(failure) = model.state else {
            Issue.record("Expected a typed failure")
            return
        }
        #expect(failure == .unsupported)
    }

    @Test
    func liveDataStopsPollingAndKeepsItsBufferBounded() async throws {
        let signal = LiveDataSignal(
            id: "engineRPM", mode: 1, pid: "0C", command: "010C", responseMode: "41",
            name: "Engine RPM", unit: "rpm", byteCount: 2,
            transform: LiveDataTransform(kind: .unsigned16BE, scale: 0.25, offset: 0),
            precision: 0, pollIntervalMs: 0
        )
        let reader = LiveDataStub(signal: signal)
        let model = LiveDataToolModel(reader: reader)

        await model.load()
        try await Task.sleep(for: .milliseconds(20))
        model.stopSampling()
        let stoppedCount = reader.readCount
        try await Task.sleep(for: .milliseconds(10))

        #expect(stoppedCount > 0)
        #expect(reader.readCount == stoppedCount)
        #expect(model.samples.count <= 60)
        #expect(!model.isSampling)
    }
}

private struct TroubleCodeStub: TroubleCodeReading {
    let result: Result<TroubleCodeReport, any Error & Sendable>

    func readTroubleCodes() async throws -> TroubleCodeReport {
        try result.get()
    }
}

private struct ReadinessStub: ReadinessReading {
    let result: Result<ReadinessReport, any Error & Sendable>

    func readReadiness() async throws -> ReadinessReport {
        try result.get()
    }
}

@MainActor
private final class LiveDataStub: LiveDataReading, @unchecked Sendable {
    let signal: LiveDataSignal
    private(set) var readCount = 0

    init(signal: LiveDataSignal) {
        self.signal = signal
    }

    func readLiveDataManifest() -> LiveDataManifest {
        LiveDataManifest(
            id: "test", catalogVersion: "1.0.0", signals: [signal], limitations: []
        )
    }

    func readLiveDataSample(for signal: LiveDataSignal) -> LiveDataSample {
        readCount += 1
        return LiveDataSample(signalID: signal.id, value: Double(readCount))
    }
}
