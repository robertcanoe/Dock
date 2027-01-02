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

    func response(to request: HTTPRequest) async throws -> HTTPResponse {
        lock.withLock { received.append(request) }
        if let answer = answers.first(where: { request.url.absoluteString.contains($0.path) }) {
            return HTTPResponse(data: Data(answer.json.utf8), status: status)
        }
        return HTTPResponse(data: try result.get(), status: status)
    }
}

/// Cliente HTTP que decide cada respuesta según lo que se le pide.
final class ScriptedHTTPClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private let answer: @Sendable (_ request: HTTPRequest, _ count: Int) throws -> HTTPResponse
    private var received: [HTTPRequest] = []

    /// `count` es cuántas veces se ha pedido ya esa misma dirección, contando esta.
    init(_ answer: @escaping @Sendable (_ request: HTTPRequest, _ count: Int) throws -> HTTPResponse) {
        self.answer = answer
    }

    var requests: [HTTPRequest] { lock.withLock { received } }

    func requests(to path: String) -> [HTTPRequest] { requests.filter { $0.url.absoluteString.contains(path) } }

    func response(to request: HTTPRequest) async throws -> HTTPResponse {
        let count = lock.withLock {
            received.append(request)
            return received.count { $0.url == request.url }
        }
        return try answer(request, count)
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
    var onFirmwareVersion: ((UUID, String) -> Void)?
    private(set) var connected: [UUID] = []
    private(set) var disconnected: [UUID] = []

    /// Si se indica, es lo que contesta para cualquier reloj.
    var state: WatchConnection?

    func connection(to id: UUID) -> WatchConnection { state ?? (connected.contains(id) ? .connected : .disconnected) }
    func startScan(includingAll: Bool) { isScanning = true }
    func stopScan() { isScanning = false }
    func connect(to id: UUID) { connected.append(id) }
    func reconnect(to id: UUID) { connect(to: id) }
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

/// Cuenta de Smart Life de mentira que apunta las órdenes que recibe.
final class StubSmartHome: SmartHomeServing, @unchecked Sendable {
    private let lock = NSLock()
    private var listings: [SmartHomeListing]
    private var failure: SmartHomeError?
    private var received: [SmartHomeCommand] = []

    init(_ listings: [SmartHomeListing] = []) { self.listings = listings }

    var commands: [SmartHomeCommand] { lock.withLock { received } }
    func answer(_ listings: [SmartHomeListing]) { lock.withLock { self.listings = listings; failure = nil } }
    func fail(with error: SmartHomeError) { lock.withLock { failure = error } }

    private func check() throws { if let failure = lock.withLock({ failure }) { throw failure } }

    func deviceCount() async throws -> Int {
        try check()
        return lock.withLock { listings.count }
    }

    func devices(known: [SmartHomeState]) async throws -> [SmartHomeListing] {
        try check()
        return lock.withLock { listings }
    }

    func refreshed(_ device: SmartHomeState) async throws -> SmartHomeState {
        try check()
        return lock.withLock { listings.first { $0.state.tuyaID == device.tuyaID }?.state ?? device }
    }

    func send(_ command: SmartHomeCommand, to device: SmartHomeState) async throws {
        lock.withLock { received.append(command) }
        try check()
    }
}

/// Cuenta de Dreamehome de mentira que apunta las órdenes que recibe.
final class StubVacuums: VacuumServing, @unchecked Sendable {
    private let lock = NSLock()
    private let secrets: MemorySecrets
    /// Lo que contesta en cada lectura; la última respuesta se repite.
    private var answers: [[VacuumListing]]
    private var readFailures: [any Error] = []
    private var alwaysFails = false
    private var sendFailure: DreameError?
    private var received: [VacuumCommand] = []
    private var mapAnswer: Result<VacuumMap, DreameError> = .failure(.noMap)
    private var mapRequests = 0

    init(_ robots: [VacuumListing] = [], secrets: MemorySecrets = MemorySecrets()) {
        answers = [robots]
        self.secrets = secrets
    }

    var commands: [VacuumCommand] { lock.withLock { received } }
    /// Veces que se ha pedido el mapa.
    var mapCount: Int { lock.withLock { mapRequests } }
    func answerMap(_ answer: Result<VacuumMap, DreameError>) { lock.withLock { mapAnswer = answer } }
    func answer(_ answers: [VacuumListing]...) { lock.withLock { self.answers = answers; readFailures = [] } }
    /// Falla siempre o solo la próxima vez.
    func failReading(with error: any Error, once: Bool = false) {
        lock.withLock { readFailures = [error]; alwaysFails = !once }
    }
    func failSending(with error: DreameError?) { lock.withLock { sendFailure = error } }

    func signIn(with credentials: DreameCredentials) async throws {
        guard credentials.password == "buena" else { throw DreameError.wrongCredentials(answer: nil) }
        let session = DreameSession(
            email: credentials.email, region: credentials.region, accessToken: "a", expiresAt: .distantFuture
        )
        secrets.save(session.secret, as: DreameSession.secretName)
    }

    func robots() async throws -> [VacuumListing] {
        try lock.withLock {
            if let failure = readFailures.first {
                if !alwaysFails { readFailures = [] }
                throw failure
            }
            return answers.count > 1 ? answers.removeFirst() : answers[0]
        }
    }

    func map(of robot: VacuumState) async throws -> VacuumMap {
        try lock.withLock {
            mapRequests += 1
            return mapAnswer
        }.get()
    }

    func send(_ command: VacuumCommand, to robot: VacuumState) async throws {
        try lock.withLock {
            received.append(command)
            if let sendFailure { throw sendFailure }
        }
    }
}

/// Antena de mentira. Cada vía contesta o falla por separado, y apunta por dónde se le pregunta.
final class StubStarlink: StarlinkServing, @unchecked Sendable {
    private let lock = NSLock()
    private let secrets: MemorySecrets
    private var status = StarlinkStatus()
    private var failures: [StarlinkRoute: any Error] = [:]
    private var listings: [StarlinkListing] = []
    private var refusals = 0
    private var received: [StarlinkRoute] = []

    static let dishID = "ut01"

    init(secrets: MemorySecrets = MemorySecrets()) { self.secrets = secrets }

    /// Vías por las que se ha preguntado cómo está.
    var asked: [StarlinkRoute] { lock.withLock { received } }
    func answer(_ status: StarlinkStatus) { lock.withLock { self.status = status } }
    /// Con `nil`, esa vía vuelve a contestar.
    func fail(_ route: StarlinkRoute, with error: (any Error)?) { lock.withLock { failures[route] = error } }
    func list(_ listings: StarlinkListing...) { lock.withLock { self.listings = listings } }

    private func check(_ route: StarlinkRoute) throws {
        if let error = lock.withLock({ failures[route] }) { throw error }
    }

    func reading(of dish: StarlinkState?, via route: StarlinkRoute) async throws -> StarlinkReading {
        lock.withLock { received.append(route) }
        try check(route)
        return StarlinkReading(
            dishID: dish?.dishID ?? Self.dishID, routerID: "Router-01", route: route, status: lock.withLock { status }
        )
    }

    func history(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkHistory {
        try check(route)
        return StarlinkHistory(samples: [StarlinkHistory.Sample(latency: 20)])
    }

    func skyMap(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkSkyMap {
        try check(route)
        return StarlinkSkyMap(size: 2, cells: [1, 1, 0, -1])
    }

    func wifi(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkWifi {
        try check(route)
        guard route == .remote else { throw StarlinkError.routerNotFound }
        return StarlinkWifi(clients: [StarlinkClient(id: "1", name: "Tele")])
    }

    /// Las primeras veces que se entre, la sesión no valdrá todavía.
    func refuseSignIn(times: Int) { lock.withLock { refusals = times } }

    func signIn(with session: StarlinkSession) async throws {
        let isRefused = lock.withLock {
            refusals -= 1
            return refusals >= 0
        }
        guard session.isComplete, !isRefused else { throw ServiceError.http(403) }
        secrets.save(session.secret, as: StarlinkSession.secretName)
    }

    func dishes() async throws -> [StarlinkListing] { lock.withLock { listings } }
    func plan(of dish: StarlinkState) async throws -> StarlinkPlan { StarlinkPlan(name: "Residencial") }
}

final class StubNetwork: NetworkMonitoring {
    var onChange: (() -> Void)?
}

final class MemorySecrets: SecretStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var secrets: [String: String] = [:]

    func read(_ name: String) -> String? { lock.withLock { secrets[name] } }
    func save(_ secret: String?, as name: String) { lock.withLock { secrets[name] = secret } }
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
        alerts: any UpdateAlerting = StubAlerts(),
        smartHome: any SmartHomeServing = StubSmartHome(),
        vacuums: any VacuumServing = StubVacuums(),
        starlink: any StarlinkServing = StubStarlink(),
        network: any NetworkMonitoring = StubNetwork(),
        secrets: any SecretStoring = MemorySecrets()
    ) -> DockServices {
        DockServices(
            store: store, local: local, appleUpdates: appleUpdates, corosFirmware: corosFirmware, watch: watch,
            hosts: hosts, localNetwork: StubLocalNetwork(), alerts: alerts, smartHome: smartHome, vacuums: vacuums,
            starlink: starlink, network: network, secrets: secrets
        )
    }
}

extension DevicesViewModel {
    convenience init(services: DockServices) {
        self.init(isDemo: false) { _ in services }
    }
}
