import Foundation

/// Descarga de datos por HTTPS. Los tests lo sustituyen por respuestas fijas.
protocol HTTPClient: Sendable {
    /// Devuelve el cuerpo de la respuesta, o lanza `ServiceError` si no es correcta.
    func data(from url: URL) async throws -> Data
}
