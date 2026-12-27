import Foundation

struct HTTPRequest: Hashable, Sendable {
    let url: URL
    var method = "GET"
    var headers: [String: String] = [:]
    var body: Data?
}

/// Peticiones por HTTPS. Los tests lo sustituyen por respuestas fijas.
protocol HTTPClient: Sendable {
    /// Devuelve la respuesta aunque sea un error del servidor. Solo lanza `ServiceError` si no llega ninguna.
    func response(to request: HTTPRequest) async throws -> (data: Data, status: Int)
}

extension HTTPClient {
    /// Descarga un recurso, o lanza `ServiceError` si la respuesta no es correcta.
    func data(from url: URL) async throws -> Data {
        let (data, status) = try await response(to: HTTPRequest(url: url))
        guard 200..<300 ~= status else { throw ServiceError.http(status) }
        return data
    }
}
