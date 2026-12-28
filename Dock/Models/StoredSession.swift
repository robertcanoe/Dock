import Foundation

/// Sesión de una cuenta, que se guarda entera en el llavero para no tener que volver a entrar.
protocol StoredSession: Codable {
    /// Nombre con el que se guarda. Si cambia, al actualizar la app se pierde la sesión.
    static var secretName: String { get }
}

extension StoredSession {
    init?(secret: String?) {
        guard let data = secret.map({ Data($0.utf8) }), let session = try? JSONDecoder().decode(Self.self, from: data)
        else { return nil }
        self = session
    }

    /// La sesión en un texto.
    var secret: String? {
        (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) }
    }
}
