import Foundation

/// Última versión publicada para un dispositivo, tal y como la anuncia su fuente oficial.
struct UpdateInfo: Codable, Hashable, Sendable {
    let latestVersion: String
    var build: String?
    var releaseDate: Date?
    var notesURL: URL?
    /// Resumen de cambios, un punto por elemento.
    var highlights: [String] = []
    var checkedAt: Date = .now

    /// Estado de una instalación concreta frente a esta versión.
    func status(installed: String?) -> UpdateStatus {
        guard let installed = installed.flatMap(SemanticVersion.init),
              let latest = SemanticVersion(latestVersion)
        else { return .unknown }
        return installed < latest ? .available(latestVersion) : .upToDate
    }
}

/// Fuente oficial de la que se obtiene la última versión.
enum UpdateSource: Hashable, Sendable {
    /// Firmwares firmados por Apple para un identificador de hardware.
    case apple(identifier: String)
    /// Artículo de *Release Notes* de COROS.
    case coros(notes: URL)
}

enum UpdateStatus: Hashable, Sendable {
    /// Falta un dato del usuario (modelo o versión instalada) para poder comparar.
    case notConfigured
    /// Configurado, pero todavía no se ha consultado la última versión.
    case unknown
    case upToDate
    case available(String)

    var title: String {
        switch self {
        case .notConfigured: "Sin configurar"
        case .unknown: "Sin comprobar"
        case .upToDate: "Al día"
        case .available: "Actualización disponible"
        }
    }

    var symbolName: String {
        switch self {
        case .notConfigured: "slider.horizontal.3"
        case .unknown: "questionmark.circle"
        case .upToDate: "checkmark.circle.fill"
        case .available: "arrow.down.circle.fill"
        }
    }

    var isAvailable: Bool {
        if case .available = self { true } else { false }
    }
}
