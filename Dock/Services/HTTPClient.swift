import Foundation

struct HTTPRequest: Hashable, Sendable {
    let url: URL
    var method = "GET"
    var headers: [String: String] = [:]
    var body: Data?
    /// Es para algo de la red de casa: no sale por los datos móviles y, si no contesta enseguida, es que no está.
    var isLocal = false
}

struct HTTPResponse: Sendable {
    let data: Data
    let status: Int
    /// Con el nombre en minúsculas, porque en HTTP da igual cómo se escriba.
    var headers: [String: String] = [:]
    /// Cookies que trae la respuesta. Las que valen `nil` son para borrar.
    var cookies: [String: String?] = [:]
}

/// Peticiones por HTTP. Los tests lo sustituyen por respuestas fijas.
protocol HTTPClient: Sendable {
    /// Devuelve la respuesta aunque sea un error del servidor. Solo lanza `ServiceError` si no llega ninguna.
    func response(to request: HTTPRequest) async throws -> HTTPResponse
}

extension HTTPClient {
    /// Descarga un recurso, o lanza `ServiceError` si la respuesta no es correcta.
    func data(from url: URL) async throws -> Data {
        let response = try await response(to: HTTPRequest(url: url))
        guard 200..<300 ~= response.status else { throw ServiceError.http(response.status) }
        return response.data
    }
}
