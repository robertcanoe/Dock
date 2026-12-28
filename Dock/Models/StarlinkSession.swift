import Foundation

/// Sesión abierta en starlink.com: las cookies con las que la web reconoce al usuario.
struct StarlinkSession: StoredSession, Hashable, Sendable {
    static let secretName = "starlink-session"
    /// La que dura semanas y sirve para renovar las demás. Aparece al terminar de entrar.
    private static let mainCookie = "Starlink.Com.Sso"

    var cookies: [String: String]
    /// De quién es la cuenta.
    var email: String?

    /// Se ha terminado de entrar en la cuenta.
    var isComplete: Bool { cookies[Self.mainCookie] != nil }

    /// Las cookies tal como van en una petición.
    var header: String { cookies.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "; ") }
}
