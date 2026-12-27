import Foundation
import Observation

/// Estado de la biblioteca de dispositivos y operaciones que las vistas pueden pedir.
@MainActor
@Observable
final class DevicesViewModel {
    private(set) var devices: [Device]
    private(set) var isRefreshing = false

    init(devices: [Device]) {
        self.devices = devices
    }

    var pendingUpdates: [Device] { devices.filter(\.hasPendingUpdate) }

    func device(_ id: Device.ID) -> Device? {
        devices.first { $0.id == id }
    }

    /// Dispositivos cuyo nombre, modelo o tipo contiene el texto, sin distinguir tildes ni mayúsculas.
    func devices(matching query: String) -> [Device] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return devices }
        return devices.filter { device in
            [device.name, device.modelName, device.modelIdentifier, device.type.title]
                .compactMap { $0 }
                .contains { $0.localizedStandardContains(query) }
        }
    }

    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        // Los servicios reales llegan en las fases 3 a 5; hasta entonces solo hay datos de demostración.
        try? await Task.sleep(for: .seconds(0.8))
    }
}
