import Foundation

/// Equipo que se anuncia en la red local con Bonjour.
struct NearbyHost: Identifiable, Hashable, Sendable {
    let name: String
    /// Servicios que anuncia y que Dock sabe abrir.
    var services: Set<RemoteService.Kind> = []

    var id: String { name }

    /// Sistema más probable, por el nombre con el que se anuncia. Solo sirve de punto de partida: en
    /// el formulario se puede cambiar.
    var likelyKind: RemoteHost.Kind {
        let name = name.lowercased()
        if name.contains("raspberry") { return .raspberryPi }
        if name.contains("mac") { return .mac }
        // Windows pone nombres como DESKTOP-4F2A9KQ si no se cambian.
        if name.hasPrefix("desktop-") || name.hasPrefix("laptop-") || name.contains("windows") { return .windows }
        return .linux
    }
}

enum LocalNetworkStatus: Equatable, Sendable {
    /// Todavía no se ha buscado, así que iOS aún no ha pedido permiso.
    case idle
    case browsing
    case denied
    case failed
}

/// Búsqueda de equipos en la red local.
@MainActor
protocol LocalNetworkBrowsing: AnyObject {
    var status: LocalNetworkStatus { get }
    var hosts: [NearbyHost] { get }

    func start()
    func stop()

    /// Averigua el nombre `.local` con el que se llega al equipo.
    func resolveAddress(of host: NearbyHost) async -> String?
}
