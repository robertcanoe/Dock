import Foundation

protocol CorosFirmwareChecking: Sendable {
    /// Última versión publicada en un artículo de *Release Notes*.
    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo
}

/// Descarga el artículo oficial de COROS y extrae la última versión de firmware.
struct CorosFirmwareService: CorosFirmwareChecking {
    let http: any HTTPClient

    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo {
        let html = String(decoding: try await http.data(from: notesURL), as: UTF8.self)
        guard let release = CorosReleaseNotesParser.latestRelease(in: html) else {
            throw ServiceError.noFirmwareInNotes
        }
        return UpdateInfo(
            latestVersion: release.version,
            releaseDate: release.date,
            notesURL: notesURL,
            highlights: release.highlights
        )
    }
}
