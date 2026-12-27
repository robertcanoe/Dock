import Foundation

/// Última versión que Apple firma para un modelo concreto.
struct AppleRelease: Equatable, Sendable {
    /// Nombre comercial del modelo, por ejemplo «iPhone 15 Pro».
    let modelName: String
    let update: UpdateInfo
}

protocol AppleUpdateChecking: Sendable {
    /// Busca la última versión firmada para un identificador como `iPhone16,1` o `iPad14,5`.
    func latestRelease(for identifier: String) async throws -> AppleRelease
}

/// Consulta en ipsw.me los firmwares de un modelo y se queda con el más reciente que Apple firma.
/// Una versión sin firmar ya no se puede instalar, así que no cuenta como actualización.
struct AppleUpdateService: AppleUpdateChecking {
    let http: any HTTPClient

    func latestRelease(for identifier: String) async throws -> AppleRelease {
        guard let url = Self.endpoint(for: identifier) else { throw ServiceError.unknownModel(identifier) }
        let data = try await http.data(from: url)
        // A un modelo que no conoce, ipsw.me no contesta 404, sino 200 con el texto «An error occurred.».
        guard data.first == UInt8(ascii: "{") else { throw ServiceError.unknownModel(identifier) }
        return try Self.parse(data)
    }

    static func endpoint(for identifier: String) -> URL? {
        guard identifier.wholeMatch(of: /[A-Za-z]+\d+,\d+/) != nil else { return nil }
        return URL(string: "https://api.ipsw.me/v4/device/\(identifier)?type=ipsw")
    }

    static func parse(_ data: Data, checkedAt: Date = .now) throws -> AppleRelease {
        guard let response = try? JSONDecoder().decode(DeviceResponse.self, from: data) else {
            throw ServiceError.unexpectedFormat
        }
        let newest = response.firmwares
            .filter(\.signed)
            .compactMap { firmware in SemanticVersion(firmware.version).map { (version: $0, firmware: firmware) } }
            .max { ($0.version, $0.firmware.publishedAt) < ($1.version, $1.firmware.publishedAt) }?
            .firmware
        guard let newest else { throw ServiceError.noSignedFirmware }

        return AppleRelease(
            modelName: response.name,
            update: UpdateInfo(
                latestVersion: newest.version,
                build: newest.buildid,
                releaseDate: newest.releaseDate,
                notesURL: AppleReleaseNotes.url(identifier: response.identifier, version: newest.version),
                checkedAt: checkedAt
            )
        )
    }

    private struct DeviceResponse: Decodable {
        let name: String
        let identifier: String
        let firmwares: [Firmware]
    }

    private struct Firmware: Decodable {
        let version: String
        let buildid: String
        let releasedate: String?
        let signed: Bool

        var releaseDate: Date? { releasedate.flatMap { try? Date($0, strategy: .iso8601) } }
        /// Desempata dos compilaciones de la misma versión.
        var publishedAt: Date { releaseDate ?? .distantPast }
    }
}

/// Artículos de soporte de Apple con las novedades de cada versión. Sin idioma en la dirección,
/// Apple redirige al del usuario.
enum AppleReleaseNotes {
    private static let iOS = [18: 121161, 26: 123075, 27: 149076]
    private static let iPadOS = [18: 121162, 26: 123074, 27: 149075]
    /// Listado general de actualizaciones, para versiones cuyo artículo todavía no conocemos.
    private static let allReleases = 100100

    static func url(identifier: String, version: String) -> URL? {
        let articles = identifier.hasPrefix("iPad") ? iPadOS : iOS
        let major = SemanticVersion(version)?.components.first
        let article = major.flatMap { articles[$0] } ?? allReleases
        return URL(string: "https://support.apple.com/\(article)")
    }
}
