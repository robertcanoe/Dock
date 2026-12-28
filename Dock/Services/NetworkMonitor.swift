import Network

/// Cambios de red que cuenta iOS. No gasta nada mientras la red es la misma.
final class NetworkMonitor: NetworkMonitoring {
    var onChange: (() -> Void)?

    private let monitor = NWPathMonitor()
    private var current: String?

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let network = Self.name(of: path)
            Task { @MainActor in self?.update(network) }
        }
        monitor.start(queue: .main)
    }

    deinit { monitor.cancel() }

    /// La primera vez no es un cambio: es la red en la que ya se estaba.
    private func update(_ network: String) {
        defer { current = network }
        if let current, current != network { onChange?() }
    }

    /// Dos wifis distintos se diferencian por la dirección de su router.
    nonisolated private static func name(of path: NWPath) -> String {
        "\(path.status) \(path.availableInterfaces.first?.name ?? "") \(path.gateways)"
    }
}
