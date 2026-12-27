import Foundation

/// Lectura real: abre el archivo con el permiso guardado y espera a que iCloud lo descargue si hace falta.
struct BatteryFileService: BatteryFileReading {
    func battery(in file: BatteryFile) async throws -> BatteryInfo {
        try await withCheckedThrowingContinuation { continuation in
            // `NSFileCoordinator` bloquea su hilo mientras espera, así que no puede ser uno de los de Swift.
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try read(file) })
            }
        }
    }

    private func read(_ file: BatteryFile) throws -> BatteryInfo {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: file.bookmark, bookmarkDataIsStale: &isStale) else {
            throw BatteryFileError.unreadable
        }
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        // Sin buena conexión, la descarga podría no terminar nunca. `cancel()` admite llamadas desde
        // cualquier hilo.
        nonisolated(unsafe) let coordinator = NSFileCoordinator()
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { coordinator.cancel() }

        var contents: (text: String, date: Date)?
        coordinator.coordinate(readingItemAt: url, error: nil) { url in
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
            let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            contents = (text, date ?? .now)
        }
        guard let contents else { throw BatteryFileError.unreadable }
        guard let level = BatteryFile.level(in: contents.text) else { throw BatteryFileError.noLevel }
        return BatteryInfo(level: level, readAt: contents.date)
    }
}

extension BatteryFile {
    /// Guarda el permiso de un archivo que el usuario acaba de elegir.
    init(picked url: URL) throws {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        self.init(name: url.lastPathComponent, bookmark: try url.bookmarkData(options: .minimalBookmark))
    }
}
