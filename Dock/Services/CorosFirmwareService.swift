import Foundation

protocol CorosFirmwareChecking: Sendable {
    /// Última versión publicada en un artículo de *Release Notes*.
    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo
}

/// Lee el artículo oficial de COROS y extrae la última versión de firmware.
///
/// La web de soporte tiene una comprobación antibots y contesta 403 a lo que no sea un navegador.
/// Es un centro de ayuda de Zendesk, cuya API pública devuelve ese mismo artículo sin cuenta ni
/// clave, así que los artículos se piden ahí. Cualquier otra página de COROS se descarga tal cual.
struct CorosFirmwareService: CorosFirmwareChecking {
    let http: any HTTPClient

    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo {
        guard let release = CorosReleaseNotesParser.latestRelease(in: try await html(of: notesURL)) else {
            throw ServiceError.noFirmwareInNotes
        }
        return UpdateInfo(
            latestVersion: release.version,
            releaseDate: release.date,
            notesURL: notesURL,
            highlights: release.highlights
        )
    }

    private func html(of notesURL: URL) async throws -> String {
        do {
            guard let articleURL = Self.articleAPI(for: notesURL) else {
                return String(decoding: try await http.data(from: notesURL), as: UTF8.self)
            }
            let data = try await http.data(from: articleURL)
            guard let response = try? JSONDecoder().decode(ArticleResponse.self, from: data) else {
                throw ServiceError.unexpectedFormat
            }
            return response.article.body
        } catch ServiceError.http(403) {
            throw ServiceError.corosRefused
        }
    }

    /// Dirección en la API de un artículo como `…/hc/es/articles/123-Titulo`, o `nil` si no lo es.
    /// Siempre en inglés, que es el idioma de las fechas que entiende el parser.
    static func articleAPI(for notesURL: URL) -> URL? {
        guard notesURL.host()?.lowercased() == "support.coros.com",
              let id = notesURL.path().firstMatch(of: /\/articles\/(\d+)/)?.output.1
        else { return nil }
        return URL(string: "https://support.coros.com/api/v2/help_center/en-us/articles/\(id).json")
    }

    private struct ArticleResponse: Decodable {
        struct Article: Decodable {
            /// Contenido del artículo, en HTML.
            let body: String
        }

        let article: Article
    }
}
