import Foundation

extension DockServices {
    /// Servicios del modo demo: sin red, sin Bluetooth y sin tocar la biblioteca real.
    static func demo() -> DockServices {
        DockServices(
            store: DemoDeviceStore(),
            local: DemoLocalDeviceService(),
            appleUpdates: DemoAppleUpdateService()
        )
    }
}

/// Parte siempre de los datos ficticios y olvida los cambios al salir del modo demo.
private struct DemoDeviceStore: DeviceStoring {
    func load() -> [Device]? { DemoData.devices() }
    func save(_ devices: [Device]) {}
}

private final class DemoLocalDeviceService: LocalDeviceProviding {
    var onBatteryChange: (() -> Void)?

    func snapshot() -> LocalDeviceSnapshot {
        let iPhone = DemoData.iPhone()
        return LocalDeviceSnapshot(
            modelIdentifier: iPhone.modelIdentifier ?? "",
            systemVersion: iPhone.installedVersion ?? "",
            battery: iPhone.battery
        )
    }
}

private struct DemoAppleUpdateService: AppleUpdateChecking {
    func latestRelease(for identifier: String) async throws -> AppleRelease {
        // Una espera breve deja ver los indicadores de progreso.
        try await Task.sleep(for: .seconds(0.8))
        let device = identifier.hasPrefix("iPad") ? DemoData.iPad() : DemoData.iPhone()
        guard let modelName = device.modelName, var update = device.update else { throw ServiceError.unexpectedFormat }
        update.checkedAt = .now
        return AppleRelease(modelName: modelName, update: update)
    }
}
