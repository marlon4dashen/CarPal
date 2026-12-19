import Testing
@testable import CarPal

@MainActor
struct MonitoringReadinessTests {
    @Test func statusRequiresEvidence() {
        func status(_ enabled: Bool = true, demo: Bool = false, saved: Bool = true,
                    radioOff: Bool = false, blocked: Bool = false, limited: Bool = false, obd: Bool = false, phone: Bool = false) -> MonitoringReadiness {
            .resolve(automatic: enabled, simulated: demo, saved: saved, radioOff: radioOff, blocked: blocked, limited: limited, obd: obd, phone: phone)
        }
        #expect(status(false, obd: true) == .off)
        #expect(status(demo: true, obd: true) == .demo)
        #expect(status(saved: false) == .setup)
        #expect(status() == .waiting)
        #expect(status(limited: true) == .limited)
        #expect(status(radioOff: true, obd: true) == .bluetooth)
        #expect(status(blocked: true) == .blocked)
        #expect(status(radioOff: true, phone: true) == .phone)
        #expect(status(obd: true, phone: true) == .recording)
    }
}
