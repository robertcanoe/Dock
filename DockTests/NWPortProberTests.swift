import Foundation
import Network
import Testing
@testable import Dock

/// Conexiones reales contra este mismo equipo.
struct NWPortProberTests {
    private let prober = NWPortProber()

    @Test func detectsOpenAndClosedPorts() async throws {
        let listener = try NWListener(using: .tcp, on: .any)
        listener.newConnectionHandler = { $0.cancel() }
        let port = await withCheckedContinuation { (continuation: CheckedContinuation<Int, Never>) in
            listener.stateUpdateHandler = { [weak listener] state in
                if case .ready = state { continuation.resume(returning: Int(listener?.port?.rawValue ?? 0)) }
            }
            listener.start(queue: .global())
        }

        let open = await prober.probe(address: "127.0.0.1", port: port, timeout: .seconds(5))
        guard case .open(let latency) = open else {
            Issue.record("Se esperaba un puerto abierto y ha salido \(open)")
            return
        }
        #expect(latency > 0 && latency < 5)

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            listener.stateUpdateHandler = { if case .cancelled = $0 { continuation.resume() } }
            listener.cancel()
        }
        #expect(await prober.probe(address: "127.0.0.1", port: port, timeout: .seconds(5)) == .refused)
    }

    @Test func givesUpWhenNobodyAnswers() async {
        // 192.0.2.0/24 está reservada para documentación: nunca contesta.
        let start = ContinuousClock.now
        let result = await prober.probe(address: "192.0.2.1", port: 22, timeout: .seconds(1))
        #expect(result == .noResponse)
        #expect(start.duration(to: .now) < .seconds(4))
    }

    @Test func rejectsImpossiblePorts() async {
        #expect(await prober.probe(address: "127.0.0.1", port: 70_000, timeout: .seconds(1)) == .noResponse)
    }
}
