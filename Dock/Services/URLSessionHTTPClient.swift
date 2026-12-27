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

    func response(to request: HTTPRequest) async throws -> (data: Data, status: Int) {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.allHTTPHeaderFields = request.headers
        urlRequest.httpBody = request.body
        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let response = response as? HTTPURLResponse else { throw ServiceError.unexpectedFormat }
            return (data, response.statusCode)
        } catch let error as URLError {
            throw ServiceError(error)
        }
    }
}
