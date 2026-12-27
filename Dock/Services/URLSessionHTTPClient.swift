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

    func data(from url: URL) async throws -> Data {
        do {
            let (data, response) = try await session.data(from: url)
            guard let response = response as? HTTPURLResponse else { throw ServiceError.unexpectedFormat }
            guard 200..<300 ~= response.statusCode else { throw ServiceError.http(response.statusCode) }
            return data
        } catch let error as URLError {
            throw ServiceError(error)
        }
    }
}
