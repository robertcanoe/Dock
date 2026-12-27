import Foundation
import Observation

extension DockServices {
    /// Servicios del modo demo: sin red, sin Bluetooth y sin tocar la biblioteca real.
    static func demo() -> DockServices {
        DockServices(
            store: DemoDeviceStore(),
            local: DemoLocalDeviceService(),
            appleUpdates: DemoAppleUpdateService(),
            corosFirmware: DemoCorosFirmwareService(),
            watch: DemoWatchService()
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

private struct DemoCorosFirmwareService: CorosFirmwareChecking {
    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo {
        try await Task.sleep(for: .seconds(1.1))
        guard var update = DemoData.watch().update else { throw ServiceError.noFirmwareInNotes }
        update.notesURL = notesURL
        update.checkedAt = .now
        return update
    }
}

/// Bluetooth simulado: los relojes van apareciendo y responden al cabo de un momento.
@Observable
private final class DemoWatchService: WatchBluetoothService {
    let status: BluetoothStatus = .ready
    let wouldAskForPermission = false
    private(set) var isScanning = false
    private(set) var nearby: [NearbyPeripheral] = []
    private var connections: [UUID: WatchConnection] = [:]

    @ObservationIgnored var onBatteryLevel: ((UUID, Int) -> Void)?
    @ObservationIgnored private var scan: Task<Void, Never>?

    func connection(to id: UUID) -> WatchConnection { connections[id] ?? .disconnected }

    func startScan(includingAll: Bool) {
        stopScan()
        nearby = []
        isScanning = true
        scan = Task { [weak self] in
            for peripheral in DemoData.peripherals(includingAll: includingAll) {
                try? await Task.sleep(for: .seconds(0.4))
                guard !Task.isCancelled else { return }
                self?.nearby.merge(peripheral)
            }
            self?.isScanning = false
        }
    }

    func stopScan() {
        scan?.cancel()
        isScanning = false
    }

    func connect(to id: UUID) {
        guard connections[id] != .connected else { return }
        connections[id] = .connecting
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard let self, connections[id] == .connecting else { return }
            connections[id] = .connected
            onBatteryLevel?(id, 64)
        }
    }

    func disconnect(from id: UUID) { connections[id] = nil }
}
