import Foundation

/// Guarda la lista de dispositivos entre ejecuciones.
protocol DeviceStoring: Sendable {
    /// Devuelve `nil` si todavía no se ha guardado nada.
    func load() throws -> [Device]?
    func save(_ devices: [Device]) throws
}

/// Almacén en un fichero JSON, local al iPhone.
struct FileDeviceStore: DeviceStoring {
    let url: URL

    func load() throws -> [Device]? {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode([Device].self, from: data)
        } catch {
            // Se aparta el fichero ilegible en vez de dejar que el siguiente guardado lo pise.
            try? data.write(to: url.appendingPathExtension("bak"))
            throw error
        }
    }

    func save(_ devices: [Device]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(devices).write(to: url, options: .atomic)
    }
}
