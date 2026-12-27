import Foundation

/// Equipo que se anuncia en la red local con Bonjour.
struct NearbyHost: Identifiable, Hashable, Sendable {
    let name: String
    /// Servicios que anuncia y que Dock sabe abrir.
    var services: Set<RemoteService.Kind> = []

    var id: String { name }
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
