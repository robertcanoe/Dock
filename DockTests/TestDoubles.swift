import Foundation
@testable import Dock

/// Cliente HTTP con respuestas fijas que recuerda qué se le pidió.
final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private let result: Result<Data, ServiceError>
    /// Respuestas para las direcciones que contienen cada texto; las demás reciben `result`.
    private let answers: [(path: String, json: String)]
    private let status: Int
    private var received: [HTTPRequest] = []

    init(_ result: Result<Data, ServiceError>, answers: [(path: String, json: String)] = [], status: Int = 200) {
        self.result = result
        self.answers = answers
        self.status = status
    }

    convenience init(_ text: String, status: Int = 200) { self.init(.success(Data(text.utf8)), status: status) }

    var requests: [HTTPRequest] { lock.withLock { received } }
    var requestedURLs: [URL] { requests.map(\.url) }

    func response(to request: HTTPRequest) async throws -> (data: Data, status: Int) {
        lock.withLock { received.append(request) }
        if let answer = answers.first(where: { request.url.absoluteString.contains($0.path) }) {
            return (Data(answer.json.utf8), status)
        }
        return (try result.get(), status)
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
    /// Se ejecuta antes de contestar, para simular cambios mientras la consulta está en marcha.
    var beforeAnswering: @Sendable (String) async -> Void = { _ in }

    func latestRelease(for identifier: String) async throws -> AppleRelease {
        await beforeAnswering(identifier)
        guard let version = versions[identifier] else { throw ServiceError.unknownModel(identifier) }
        return AppleRelease(modelName: "Modelo \(identifier)", update: UpdateInfo(latestVersion: version))
    }
}

struct StubCorosFirmware: CorosFirmwareChecking {
    var result: Result<String, ServiceError> = .failure(.offline)

    func latestFirmware(at notesURL: URL) async throws -> UpdateInfo {
        UpdateInfo(latestVersion: try result.get(), notesURL: notesURL)
    }
}

/// Bluetooth de mentira: apunta las órdenes y deja que el test simule las respuestas.
final class StubWatchService: WatchBluetoothService {
    var status: BluetoothStatus = .ready
    var wouldAskForPermission = false
    var isScanning = false
    var nearby: [NearbyPeripheral] = []
    var onBatteryLevel: ((UUID, Int) -> Void)?
    private(set) var connected: [UUID] = []
    private(set) var disconnected: [UUID] = []

    func connection(to id: UUID) -> WatchConnection { connected.contains(id) ? .connected : .disconnected }
    func startScan(includingAll: Bool) { isScanning = true }
    func stopScan() { isScanning = false }
    func connect(to id: UUID) { connected.append(id) }
    func disconnect(from id: UUID) { disconnected.append(id) }
}

/// Apunta los avisos en vez de enseñarlos.
final class StubAlerts: UpdateAlerting {
    var permission: AlertPermission = .granted
    private(set) var sent: [UpdateAlert] = []
    private(set) var scheduledChecks = 0

    func refreshPermission() {}
    func requestPermission() { permission = .granted }
    func send(_ alert: UpdateAlert) { sent.append(alert) }
    func scheduleNextCheck() { scheduledChecks += 1 }
}

struct StubHostChecker: HostChecking {
    var status = HostStatus()

    func check(_ host: RemoteHost) async -> HostStatus { status }
}

final class StubLocalNetwork: LocalNetworkBrowsing {
    var status: LocalNetworkStatus = .idle
    var hosts: [NearbyHost] = []

    func start() { status = .browsing }
    func stop() { status = .idle }
    func resolveAddress(of host: NearbyHost) async -> String? { "\(host.name).local" }
}

extension DockServices {
    /// Servicios de prueba: sin red, disco ni Bluetooth, con lo que el test quiera sustituir.
    static func stub(
        store: any DeviceStoring = MemoryDeviceStore(),
        local: any LocalDeviceProviding = StubLocalDevice(),
        appleUpdates: any AppleUpdateChecking = StubAppleUpdates(),
        corosFirmware: any CorosFirmwareChecking = StubCorosFirmware(),
        watch: any WatchBluetoothService = StubWatchService(),
        hosts: any HostChecking = StubHostChecker(),
        alerts: any UpdateAlerting = StubAlerts()
    ) -> DockServices {
        DockServices(
            store: store, local: local, appleUpdates: appleUpdates, corosFirmware: corosFirmware, watch: watch,
            hosts: hosts, localNetwork: StubLocalNetwork(), alerts: alerts
        )
    }
}

extension DevicesViewModel {
    convenience init(services: DockServices) {
        self.init(isDemo: false) { _ in services }
    }
}
