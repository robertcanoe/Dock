import Foundation
@testable import Dock

/// Cliente HTTP que responde siempre lo mismo y recuerda qué se le pidió.
final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private let result: Result<Data, ServiceError>
    private var urls: [URL] = []

    init(_ result: Result<Data, ServiceError>) { self.result = result }

    convenience init(_ text: String) { self.init(.success(Data(text.utf8))) }

    var requestedURLs: [URL] { lock.withLock { urls } }

    func data(from url: URL) async throws -> Data {
        lock.withLock { urls.append(url) }
        return try result.get()
    }
}

/// Almacén en memoria.
final class MemoryDeviceStore: DeviceStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var devices: [Device]?

    init(_ devices: [Device]? = nil) { self.devices = devices }

    func load() -> [Device]? { lock.withLock { devices } }
    func save(_ devices: [Device]) { lock.withLock { self.devices = devices } }
}

final class StubLocalDevice: LocalDeviceProviding {
    var onBatteryChange: (() -> Void)?
    var current: LocalDeviceSnapshot

    init(_ current: LocalDeviceSnapshot = LocalDeviceSnapshot(
        modelIdentifier: "iPhone16,1",
        systemVersion: "27.2",
        battery: BatteryInfo(level: 55, state: .unplugged, readAt: .distantPast)
    )) { self.current = current }

    func snapshot() -> LocalDeviceSnapshot { current }
}

/// Responde con la versión asignada a cada identificador; los demás son desconocidos.
struct StubAppleUpdates: AppleUpdateChecking {
    var versions: [String: String] = [:]

    func latestRelease(for identifier: String) async throws -> AppleRelease {
        guard let version = versions[identifier] else { throw ServiceError.unknownModel(identifier) }
        return AppleRelease(modelName: "Modelo \(identifier)", update: UpdateInfo(latestVersion: version))
    }
}

extension DockServices {
    /// Servicios de prueba: sin red ni disco, con lo que el test quiera sustituir.
    static func stub(
        store: any DeviceStoring = MemoryDeviceStore(),
        local: any LocalDeviceProviding = StubLocalDevice(),
        appleUpdates: any AppleUpdateChecking = StubAppleUpdates()
    ) -> DockServices {
        DockServices(store: store, local: local, appleUpdates: appleUpdates)
    }
}

extension DevicesViewModel {
    convenience init(services: DockServices) {
        self.init(isDemo: false) { _ in services }
    }
}
