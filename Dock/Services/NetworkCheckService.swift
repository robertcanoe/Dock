import Foundation

protocol HostChecking: Sendable {
    func check(_ host: RemoteHost) async -> HostStatus
}

/// Resultado de intentar abrir una conexión TCP.
enum PortProbe: Equatable, Sendable {
    case open(latency: TimeInterval)
    /// El equipo ha rechazado la conexión: está encendido, pero el puerto está cerrado.
    case refused
    case noResponse
    case localNetworkDenied
}

protocol PortProbing: Sendable {
    func probe(address: String, port: Int, timeout: Duration) async -> PortProbe
}

/// Comprueba si un equipo está en línea. Prueba sus rutas por orden de prioridad y se queda con la
/// primera que responde, así que con `Tailscale first` la red local actúa de respaldo y viceversa.
struct NetworkCheckService: HostChecking {
    let prober: any PortProbing
    var timeout: Duration = .seconds(4)

    func check(_ host: RemoteHost) async -> HostStatus {
        // Sin servicios configurados se prueba SSH: basta con que el equipo conteste, aunque rechace.
        let ports = host.services.isEmpty ? [RemoteService.Kind.ssh.defaultPort] : host.services.map(\.port)
        var isLocalNetworkDenied = false

        for endpoint in host.endpoints {
            let probes = await probe(endpoint.address, ports: ports)
            isLocalNetworkDenied = isLocalNetworkDenied || probes.values.contains(.localNetworkDenied)

            let latencies = probes.values.compactMap { if case .open(let latency) = $0 { latency } else { nil } }
            if !latencies.isEmpty || probes.values.contains(.refused) {
                return HostStatus(route: endpoint.route, latency: latencies.min(), ports: probes.mapValues(\.state))
            }
        }
        return HostStatus(isLocalNetworkDenied: isLocalNetworkDenied)
    }

    private func probe(_ address: String, ports: [Int]) async -> [Int: PortProbe] {
        await withTaskGroup(of: (Int, PortProbe).self) { group in
            for port in Set(ports) {
                group.addTask { (port, await prober.probe(address: address, port: port, timeout: timeout)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }
}

private extension PortProbe {
    var state: HostStatus.PortState {
        switch self {
        case .open: .open
        case .refused: .closed
        case .noResponse, .localNetworkDenied: .noResponse
        }
    }
}
