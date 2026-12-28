import Foundation

/// Centro de datos en el que está la cuenta. Se elige al crearla en Dreamehome y en los demás no existe.
enum DreameRegion: String, Codable, CaseIterable, Identifiable, Sendable {
    case eu
    case us
    case sg
    case ru
    case kr

    var id: Self { self }

    var title: String {
        switch self {
        case .eu: "Europa"
        case .us: "América"
        case .sg: "Asia y Oceanía"
        case .ru: "Rusia"
        case .kr: "Corea"
        }
    }
}

/// Sesión abierta en Dreamehome. La contraseña no se guarda.
struct DreameSession: StoredSession, Hashable, Sendable {
    static let secretName = "dreame-session"

    let email: String
    var region: DreameRegion
    /// Marca de la cuenta dentro de la nube, que también atiende a otras.
    var tenant = "000000"
    var accessToken: String
    /// Sirve para pedir otra sesión sin la contraseña.
    var refreshToken: String?
    var expiresAt: Date
}
