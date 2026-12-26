import Foundation

nonisolated struct CapabilityScan: Encodable, Sendable {
    enum State: String, Encodable { case checking, complete, stopped, speedUnknown, moving, disconnected }
    enum Outcome: String, Encodable { case received, noData, malformed, rejected, timeout, interrupted }
    struct Reply: Encodable, Identifiable {
        let pid: UInt8
        let command: String
        let outcome: Outcome
        let payloads: [String]
        var receivedAt = Date()
        private enum CodingKeys: String, CodingKey { case pid, command, outcome, payloads }
        var id: UInt8 { pid }
        var received: Bool { outcome == .received }
        var label: String { ParameterNames.names[pid] ?? "Other reading" }
        var value: String? {
            guard received, let hex = payloads.first, let n = UInt16(hex, radix: 16),
                  Set(payloads).count == 1 else { return nil }
            switch pid {
            case 0x5E: return String(format: "%.2f L/h", Double(n) * 0.05)
            case 0x10: return String(format: "%.2f g/s", Double(n) * 0.01)
            case 0x2F: return String(format: "%.1f%%", Double(n) * 100 / 255)
            default: return nil
            }
        }
    }

    let simulated: Bool
    let date = Date()
    var state = State.checking
    var pages = [Reply]()
    var checks = [Reply]()
    var advertised = Set<UInt8>()
    var planned = [UInt8]()
    static let probes: [UInt8] = [0x5E, 0x10, 0x2F, 0x44, 0x51, 0x52, 0x66, 0x9D, 0xA2, 0x0B, 0x0F, 0x0C, 0x03]

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    // Keep only matched service-01 response bytes. Never include adapter text or vehicle identity.
    static func read(_ pid: UInt8, from session: OBDCommandSession, timeout: Duration = .seconds(4)) async throws -> Reply {
        let command = String(format: "01%02X", pid)
        func result(_ outcome: Outcome, _ bytes: [[UInt8]] = []) -> Reply {
            Reply(pid: pid, command: command, outcome: outcome,
                  payloads: bytes.map { $0.map { String(format: "%02X", $0) }.joined() })
        }
        do {
            let raw = try await session.execute(ELMCommandRequest(command, timeout: timeout, allowsNoData: true))
            let values = ELM327Parser().modePayloads(responseMode: 0x41, pid: pid, in: raw)
            if values.isEmpty {
                return result(raw.uppercased().filter { !$0.isWhitespace } == "NODATA" ? .noData : .malformed)
            }
            let lengths: [UInt8: Int] = [3:2, 0x0C:2, 0x0D:1, 0x0B:1, 0x0F:1, 0x10:2,
                0x2F:1, 0xA6:4, 0x44:2, 0x51:1, 0x52:1, 0x5E:2, 0x66:5, 0xA2:2]
            let required = pid % 32 == 0 ? 4 : lengths[pid]
            let valid = values.allSatisfy { bytes in
                !bytes.isEmpty && (required.map { bytes.count == $0 } ?? true)
            }
            return result(valid ? .received : .malformed, values)
        } catch is CancellationError { throw CancellationError() }
        catch OBDTransportError.adapterRejectedCommand { return result(.rejected) }
        catch OBDTransportError.commandTimedOut { return result(.timeout) }
        catch OBDTransportError.invalidResponse { return result(.malformed) }
        catch { return result(.interrupted) }
    }

    static func run(in session: OBDCommandSession, simulated: Bool,
                    update: @Sendable (Self) async -> Void) async -> Self {
        var scan = Self(simulated: simulated)
        func parked() async throws -> State? {
            let speed = try await read(0x0D, from: session)
            guard speed.received else { return .speedUnknown }
            return speed.payloads.allSatisfy { $0 == "00" } ? nil : .moving
        }
        do {
            // Query each bitmap independently so a broken continuation flag cannot hide later pages.
            for base in stride(from: 0, through: 224, by: 32) {
                if base % 96 == 0, let reason = try await parked() { scan.state = reason; return scan }
                let page = try await read(UInt8(base), from: session)
                scan.pages.append(page)
                if page.outcome == .interrupted { scan.state = .disconnected; return scan }
                if page.received {
                    for payload in page.payloads {
                        guard let mask = UInt32(payload, radix: 16) else { continue }
                        // Final bit indicates another page, not a measurement (E0 + 32 overflows UInt8).
                        for bit in 0..<31 where mask & (UInt32(1) << (31 - bit)) != 0 {
                            scan.advertised.insert(UInt8(base + bit + 1))
                        }
                    }
                }
                await update(scan)
            }
            scan.planned = probes + scan.advertised.subtracting(probes).sorted()
            for (index, pid) in scan.planned.enumerated() {
                if index % 4 == 0, let reason = try await parked() { scan.state = reason; return scan }
                let reply = try await read(pid, from: session)
                scan.checks.append(reply)
                if reply.outcome == .interrupted { scan.state = .disconnected; return scan }
                if pid == 0x0D {
                    guard reply.received else { scan.state = .speedUnknown; return scan }
                    if reply.payloads.contains(where: { $0 != "00" }) { scan.state = .moving; return scan }
                }
                await update(scan)
            }
            try Task.checkCancellation()
            scan.state = .complete
        } catch { scan.state = .stopped }
        return scan
    }
}

protocol CapabilityScanning: Sendable {
    func scanCapabilities(simulated: Bool, update: @escaping @Sendable (CapabilityScan) async -> Void) async throws -> CapabilityScan
}
