import Foundation

nonisolated struct CapabilityScan: Encodable, Sendable {
    enum State: String, Encodable { case checking, complete, stopped, speedUnknown, moving, disconnected }
    enum Outcome: String, Encodable { case received, noData, malformed, rejected, timeout, interrupted, unsupportedProtocol }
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

    struct ClusterReply: Encodable, Sendable {
        let time: Date
        let request: String
        let expectedResponseID: String
        let command: String
        let label: String
        let outcome: Outcome
        let response: String?
    }

    var cluster: [ClusterReply]?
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

    static func run(in session: OBDCommandSession, simulated: Bool, checkCluster: Bool = false,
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
            if checkCluster {
                let protocolNumber: String
                do {
                    protocolNumber = try await session.execute(ELMCommandRequest("ATDPN"))
                        .uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
                } catch is CancellationError { throw CancellationError() }
                catch OBDTransportError.commandTimedOut {
                    scan.cluster = candidates.map { $0.reply(.unsupportedProtocol) }
                    await session.invalidate()
                    scan.state = .disconnected
                    return scan
                }
                catch { protocolNumber = "" }
                scan.cluster = []
                if !["6", "A6"].contains(protocolNumber) {
                    scan.cluster = candidates.map { $0.reply(.unsupportedProtocol) }
                } else {
                    await update(scan)
                    for candidate in candidates {
                        if let reason = try await parked() { scan.state = reason; return scan }
                        let result = await clusterRead(candidate, in: session)
                        if let reply = result.reply { scan.cluster?.append(reply) }
                        if !result.restored { scan.state = .disconnected; return scan }
                        if result.cancelled { scan.state = .stopped; return scan }
                        await update(scan)
                    }
                }
            }
            try Task.checkCancellation()
            scan.state = .complete
        } catch { scan.state = .stopped }
        return scan
    }
}

protocol CapabilityScanning: Sendable {
    func scanCapabilities(simulated: Bool, checkCluster: Bool, update: @escaping @Sendable (CapabilityScan) async -> Void) async throws -> CapabilityScan
}

extension CapabilityScan {
    nonisolated struct Candidate: Sendable {
        let address: String
        let responder: String
        let command: String
        let positive: [String]
        let length: Int
        let label: String

        func reply(_ outcome: Outcome, _ response: String? = nil, time: Date = Date()) -> ClusterReply {
            ClusterReply(time: time, request: address, expectedResponseID: responder,
                         command: command, label: label, outcome: outcome, response: response)
        }
    }

    nonisolated static let candidates = [
        Candidate(address: "7C0", responder: "7C8", command: "2129", positive: ["61", "29"], length: 3, label: "Fuel signal"),
        Candidate(address: "701", responder: "709", command: "220103", positive: ["62", "01", "03"], length: 7, label: "Odometer"),
        Candidate(address: "700", responder: "708", command: "221017", positive: ["62", "10", "17"], length: 5, label: "Injection volume"),
        Candidate(address: "700", responder: "708", command: "221018", positive: ["62", "10", "18"], length: 5, label: "Port injection time")
    ]

    nonisolated private static func clusterRead(_ candidate: Candidate, in session: OBDCommandSession) async -> (reply: ClusterReply?, restored: Bool, cancelled: Bool) {
        let time = Date()
        var result = candidate.reply(.interrupted, time: time)
        var cancelled = false
        var uncertain = false
        do {
            try await configureCluster("ATH1", session)
            try await configureCluster("ATSH" + candidate.address, session)
            let raw = try await session.execute(ELMCommandRequest(candidate.command, timeout: .seconds(3), allowsNoData: true))
            let parsed = parseCluster(raw, candidate: candidate)
            result = candidate.reply(parsed.0, parsed.1, time: time)
        } catch is CancellationError {
            cancelled = true
        } catch OBDTransportError.commandTimedOut {
            result = candidate.reply(.timeout, time: time)
            uncertain = true
        } catch OBDTransportError.adapterRejectedCommand {
            result = candidate.reply(.rejected, time: time)
        } catch OBDTransportError.invalidResponse {
            result = candidate.reply(.malformed, time: time)
        } catch {
            uncertain = true
        }
        let restored = await Task.detached { [uncertain] in
            let headerOK = (try? await configureCluster("ATSH7DF", session)) != nil
            let displayOK = (try? await configureCluster("ATH0", session)) != nil
            if !headerOK || !displayOK || uncertain {
                await session.invalidate()
                return false
            }
            return true
        }.value
        return (cancelled ? nil : result, restored, cancelled || Task.isCancelled)
    }

    nonisolated private static func configureCluster(_ command: String, _ session: OBDCommandSession) async throws {
        let raw = try await session.execute(ELMCommandRequest(command, timeout: .seconds(2)))
        guard raw.uppercased().trimmingCharacters(in: .whitespacesAndNewlines) == "OK" else {
            throw OBDTransportError.invalidResponse(raw)
        }
    }

    nonisolated static func parseCluster(_ raw: String, candidate: Candidate = candidates[0]) -> (Outcome, String?) {
        if raw.uppercased().filter({ !$0.isWhitespace }) == "NODATA" { return (.noData, nil) }
        let lines = raw.split(whereSeparator: \.isNewline).map { String($0.uppercased().filter { !$0.isWhitespace }) }
            .filter { $0.hasPrefix(candidate.responder) }
        guard lines.count == 1, let compact = lines.first, compact.count >= 5,
              (compact.count - 3).isMultiple(of: 2), compact.allSatisfy(\.isHexDigit) else { return (.malformed, nil) }
        let bytes = Array(compact.dropFirst(3))
        let frame = [candidate.responder] + stride(from: 0, to: bytes.count, by: 2).map {
            String(bytes[$0...($0 + 1)])
        }
        guard let length = Int(frame[1], radix: 16), (1...7).contains(length),
              frame.count >= length + 2, frame.count <= 10 else { return (.malformed, nil) }
        let payload = Array(frame.dropFirst(2).prefix(length))
        let evidence = ([candidate.responder, frame[1]] + payload).joined(separator: " ")
        if length == 3, payload[0] == "7F", payload[1] == String(candidate.command.prefix(2)) { return (.rejected, evidence) }
        guard payload.starts(with: candidate.positive) else { return (.malformed, nil) }
        return (length == candidate.length ? .received : .malformed, evidence)
    }
}
