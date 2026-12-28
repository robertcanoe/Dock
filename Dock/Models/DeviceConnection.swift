import Foundation

/// Conexión de un dispositivo: es lo que dice el punto de su tarjeta.
enum DeviceConnection: Hashable, Sendable {
    case online
    /// No responde, no se puede llegar a él o avisa de un error.
    case offline
    /// Dock está intentando conectar y todavía no se sabe.
    case connecting

    var title: String {
        switch self {
        case .online: "Online"
        case .offline: "Offline"
        case .connecting: "Conectando"
        }
    }
}
