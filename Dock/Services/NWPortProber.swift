import Foundation
import Network
import os

/// Abre una conexión TCP con `NWConnection` y la cierra en cuanto sabe si el puerto responde.
struct NWPortProber: PortProbing {
    private static let queue = DispatchQueue(label: "com.robertcanoe.Dock.port-probe")

    func probe(address: String, port: Int, timeout: Duration) async -> PortProbe {
        guard let port = UInt16(exactly: port).flatMap(NWEndpoint.Port.init(rawValue:)) else { return .noResponse }
        let connection = NWConnection(host: NWEndpoint.Host(address), port: port, using: .tcp)
        let start = ContinuousClock.now

        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // El estado, el tiempo límite y la cancelación compiten por responder: solo vale el primero.
                let pending = OSAllocatedUnfairLock<CheckedContinuation<PortProbe, Never>?>(initialState: continuation)
                let finish: @Sendable (PortProbe) -> Void = { result in
                    let continuation = pending.withLock { pending in
                        defer { pending = nil }
                        return pending
                    }
                    continuation?.resume(returning: result)
                }

                connection.stateUpdateHandler = { [weak connection] state in
                    switch state {
                    case .ready:
                        finish(.open(latency: start.duration(to: .now) / .seconds(1)))
                    case .waiting(let error), .failed(let error):
                        // NWConnection se queda en espera por si cambia la red; para saber si el
                        // equipo está en línea ahora mismo, eso ya es una respuesta.
                        let isDenied = connection?.currentPath?.unsatisfiedReason == .localNetworkDenied
                        finish(isDenied ? .localNetworkDenied : error == .posix(.ECONNREFUSED) ? .refused : .noResponse)
                    case .cancelled:
                        finish(.noResponse)
                    case .setup, .preparing:
                        break
                    @unknown default:
                        break
                    }
                }
                connection.start(queue: Self.queue)
                Self.queue.asyncAfter(deadline: .now() + timeout / .seconds(1)) { finish(.noResponse) }
            }
        } onCancel: {
            connection.cancel()
        }
        connection.cancel()
        return result
    }
}
