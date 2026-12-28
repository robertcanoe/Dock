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

/// Sesión abierta en Dreamehome. Se guarda entera en el llavero; la contraseña, no.
struct DreameSession: Codable, Hashable, Sendable {
    /// Nombre con el que se guarda en el llavero.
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

extension DreameSession {
    init?(secret: String?) {
        guard let secret, let session = try? JSONDecoder().decode(Self.self, from: Data(secret.utf8)) else { return nil }
        self = session
    }

    /// La sesión en un texto, para guardarla en el llavero.
    var secret: String? {
        (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) }
    }
}
