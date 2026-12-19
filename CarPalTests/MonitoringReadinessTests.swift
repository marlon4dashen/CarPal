import Testing
@testable import CarPal

@MainActor
struct MonitoringReadinessTests {
    @Test func statusRequiresEvidence() {
        func status(_ enabled: Bool = true, demo: Bool = false, adapter: Bool = false,
                    phone: Bool = false, limited: Bool = false) -> MonitoringReadiness {
            .resolve(automatic: enabled, simulated: demo, adapter: adapter, phone: phone, limitedPhone: limited)
        }
        #expect(status(false, adapter: true) == .off)
        #expect(status(demo: true, adapter: true) == .demo)
        #expect(status().stage == .setup)
        #expect(status(phone: true) == .phone)
        #expect(status(adapter: true) == .adapter)
        #expect(status(limited: true) == .limited)
        #expect(status(adapter: true, phone: true).stage == .full)
        for state in [MonitoringReadiness.phone, .adapter, .limited] {
            #expect(state.stage == .partial)
            #expect(MonitoringStage.partial.explanation(for: state).0 == state.rawValue)
        }
        #expect(MonitoringReadiness.off.stage == nil)
        #expect(MonitoringReadiness.demo.stage == nil)
    }
}
