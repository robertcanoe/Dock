import Foundation

/// Ordenador al que se llega por Tailscale, por la red local o por las dos.
struct RemoteHost: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case mac
        case windows
        case linux
        case raspberryPi

        var id: Self { self }

        var title: String {
            switch self {
            case .mac: "Mac"
            case .windows: "PC con Windows"
            case .linux: "Linux"
            case .raspberryPi: "Raspberry Pi"
            }
        }
    }

    enum Route: String, Codable, Sendable {
        case tailscale
        case local

        var title: String {
            switch self {
            case .tailscale: "Tailscale"
            case .local: "Red local"
            }
        }
    }

    enum Priority: String, Codable, CaseIterable, Identifiable, Sendable {
        case tailscaleFirst
        case localFirst

        var id: Self { self }

        var title: String {
            switch self {
            case .tailscaleFirst: "Tailscale first"
            case .localFirst: "Local first"
            }
        }
    }

    /// Dirección concreta por la que se puede llegar al equipo.
    struct Endpoint: Hashable, Identifiable, Sendable {
        let route: Route
        let address: String

        var id: Route { route }
    }

    var kind: Kind = .mac
    /// Nombre de MagicDNS (`equipo.tailnet.ts.net`) o IP de Tailscale.
    var tailscaleAddress: String?
    /// Nombre `.local` o IP de la red de casa.
    var localAddress: String?
    var priority: Priority = .tailscaleFirst
    var username: String?
    var services: [RemoteService] = [RemoteService(kind: .ssh), RemoteService(kind: .vnc)]
    var status: HostStatus?

    /// Direcciones configuradas, en el orden en que hay que probarlas.
    var endpoints: [Endpoint] {
        let order: [Route] = priority == .tailscaleFirst ? [.tailscale, .local] : [.local, .tailscale]
        return order.compactMap { route in address(for: route).map { Endpoint(route: route, address: $0) } }
    }

    func address(for route: Route) -> String? {
        switch route {
        case .tailscale: tailscaleAddress
        case .local: localAddress
        }
    }

    /// Dirección que usan los accesos rápidos: la que respondió la última vez o, si no se sabe, la
    /// preferida.
    var preferredAddress: String? {
        status?.route.flatMap(address(for:)) ?? endpoints.first?.address
    }

    func url(for service: RemoteService) -> URL? {
        preferredAddress.flatMap { service.url(address: $0, username: username) }
    }

    /// Se ha probado Tailscale y no contesta, aunque el equipo responda por la red local.
    var isTailscaleSilent: Bool {
        guard tailscaleAddress != nil, let status else { return false }
        return status.route == nil || status.route == .local && priority == .tailscaleFirst
    }

    /// Verdadero si una comprobación hecha con `other` sirve también para este equipo.
    func hasSameTargets(as other: RemoteHost) -> Bool {
        tailscaleAddress == other.tailscaleAddress && localAddress == other.localAddress
            && priority == other.priority && services == other.services
    }

    /// Copia con las direcciones y el usuario limpios.
    func cleanedUp() -> RemoteHost {
        var host = self
        host.tailscaleAddress = Self.normalizedAddress(tailscaleAddress)
        host.localAddress = Self.normalizedAddress(localAddress)
        let username = username?.trimmingCharacters(in: .whitespacesAndNewlines)
        host.username = username?.isEmpty == false ? username : nil
        host.services = services.filter { (1...65_535).contains($0.port) }
        return host
    }

    /// Se queda con el nombre o la IP aunque se pegue una dirección completa como
    /// `ssh://yo@equipo.local:22/`. Devuelve `nil` si no queda nada utilizable.
    static func normalizedAddress(_ text: String?) -> String? {
        guard var address = text?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if let scheme = address.range(of: "://") { address.removeSubrange(..<scheme.upperBound) }
        address = String(address.prefix { !"/?#".contains($0) })
        if let user = address.lastIndex(of: "@") { address = String(address[address.index(after: user)...]) }

        if address.hasPrefix("[") {
            address = String(address.dropFirst().prefix { $0 != "]" })
        } else if address.filter({ $0 == ":" }).count == 1 {
            // Con un solo «:», lo que sigue es un puerto; con más, es una IPv6.
            address = String(address.prefix { $0 != ":" })
        }
        while address.hasSuffix(".") { address.removeLast() }

        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_:%"))
        guard !address.isEmpty, address.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
        return address
    }
}

/// Servicio del equipo que se abre con una app externa.
struct RemoteService: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case ssh
        case vnc
        case rdp
        case web

        var id: Self { self }

        var title: String {
            switch self {
            case .ssh: "SSH"
            case .vnc: "VNC"
            case .rdp: "RDP"
            case .web: "Web"
            }
        }

        var symbolName: String {
            switch self {
            case .ssh: "terminal"
            case .vnc: "rectangle.on.rectangle"
            case .rdp: "display"
            case .web: "globe"
            }
        }

        var defaultPort: Int {
            switch self {
            case .ssh: 22
            case .vnc: 5900
            case .rdp: 3389
            case .web: 80
            }
        }
    }

    let kind: Kind
    var port: Int

    var id: Kind { kind }

    init(kind: Kind, port: Int? = nil) {
        self.kind = kind
        self.port = port ?? kind.defaultPort
    }

    func url(address: String, username: String?) -> URL? {
        // Una IPv6 va entre corchetes para no confundir sus «:» con el del puerto.
        let host = address.contains(":") ? "[\(address.replacing("%", with: "%25"))]" : address
        let user = username?.addingPercentEncoding(withAllowedCharacters: .urlUserAllowed)

        return switch kind {
        case .ssh, .vnc:
            URL(string: "\(kind.rawValue)://\(user.map { $0 + "@" } ?? "")\(host):\(port)")
        case .rdp:
            windowsAppURL(address: address, username: username)
        case .web:
            URL(string: "\([443, 8443].contains(port) ? "https" : "http")://\(host):\(port)")
        }
    }

    /// El enlace de Windows App no lleva una dirección, sino los campos de un fichero `.rdp`: «campo=tipo:valor».
    /// https://learn.microsoft.com/windows-server/remote/remote-desktop-services/remote-desktop-uri
    ///
    /// Los dos puntos van codificados, aunque Microsoft no lo haga en su ejemplo: sin codificar parecen el puerto de
    /// una dirección mal escrita, y `URL` no la acepta.
    private func windowsAppURL(address: String, username: String?) -> URL? {
        let host = address.contains(":") ? "[\(address)]" : address
        let fields: [(name: String, value: String?)] = [("full%20address", "\(host):\(port)"), ("username", username)]
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let query = fields.compactMap { field in
            field.value?.addingPercentEncoding(withAllowedCharacters: safe).map { "\(field.name)=s%3A\($0)" }
        }
        return URL(string: "rdp://\(query.joined(separator: "&"))")
    }
}

/// Resultado de la última comprobación de conectividad de un equipo.
struct HostStatus: Codable, Hashable, Sendable {
    enum PortState: String, Codable, Sendable {
        case open
        /// El equipo responde, pero nada escucha en ese puerto.
        case closed
        case noResponse
    }

    /// Ruta por la que ha respondido, o `nil` si no lo ha hecho por ninguna.
    var route: RemoteHost.Route?
    /// Segundos que ha tardado en aceptar la conexión.
    var latency: TimeInterval?
    /// Estado de cada puerto configurado en la ruta elegida.
    var ports: [Int: PortState] = [:]
    /// iOS ha impedido buscar en la red local porque falta el permiso.
    var isLocalNetworkDenied = false
    var checkedAt: Date = .now

    var isOnline: Bool { route != nil }
}
