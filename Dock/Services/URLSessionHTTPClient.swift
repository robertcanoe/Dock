import Foundation

/// Cliente real sobre `URLSession`, sin caché: siempre interesa la última versión publicada.
struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func response(to request: HTTPRequest) async throws -> HTTPResponse {
        do {
            let (data, response) = try await session.data(for: Self.urlRequest(for: request))
            guard let response = response as? HTTPURLResponse else { throw ServiceError.unexpectedFormat }
            return HTTPResponse(
                data: data, status: response.statusCode,
                headers: Self.headers(of: response),
                cookies: Self.cookies(in: response.allHeaderFields as? [String: String] ?? [:], from: request.url)
            )
        } catch let error as URLError {
            throw ServiceError(error)
        }
    }

    private static func urlRequest(for request: HTTPRequest) -> URLRequest {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.allHTTPHeaderFields = request.headers
        urlRequest.httpBody = request.body
        // Quien manda sus propias cookies también se encarga de las que lleguen.
        urlRequest.httpShouldHandleCookies = request.headers["Cookie"] == nil
        if request.isLocal {
            urlRequest.timeoutInterval = 2.5
            urlRequest.allowsCellularAccess = false
        }
        return urlRequest
    }

    private static func headers(of response: HTTPURLResponse) -> [String: String] {
        Dictionary(response.allHeaderFields.compactMap { name, value in
            (name as? String).map { ($0.lowercased(), "\(value)") }
        }) { first, _ in first }
    }

    /// iOS junta en una sola cabecera todas las cookies de la respuesta y sabe volver a separarlas.
    static func cookies(in headers: [String: String], from url: URL) -> [String: String?] {
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        return Dictionary(cookies.map { cookie in
            let hasExpired = cookie.expiresDate.map { $0 <= .now } ?? false
            return (cookie.name, hasExpired ? nil : cookie.value)
        }) { _, last in last }
    }
}
