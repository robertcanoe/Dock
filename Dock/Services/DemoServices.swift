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
            watch: DemoWatchService(),
            hosts: DemoHostChecker(),
            localNetwork: DemoLocalNetwork(),
            alerts: DemoUpdateAlerts(),
            smartHome: DemoSmartHome(),
            vacuums: DemoVacuums(),
            starlink: DemoStarlink(),
            network: DemoNetwork(),
            secrets: DemoSecrets()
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

/// Deja recorrer la interfaz de los avisos sin pedir permiso de verdad.
@Observable
private final class DemoUpdateAlerts: UpdateAlerting {
    private(set) var permission: AlertPermission = .notDetermined

    func refreshPermission() {}
    func requestPermission() { permission = .granted }
    func send(_ alert: UpdateAlert) {}
    func scheduleNextCheck() {}
}

/// Los aparatos obedecen a todo sin salir del iPhone.
private struct DemoSmartHome: SmartHomeServing {
    func deviceCount() async throws -> Int { DemoData.smartHome().count }

    func devices(known: [SmartHomeState]) async throws -> [SmartHomeListing] {
        try await Task.sleep(for: .seconds(0.6))
        let known = Dictionary(known.map { ($0.tuyaID, $0) }) { first, _ in first }
        return DemoData.smartHome().compactMap { device in
            device.home.map { SmartHomeListing(name: device.name, state: known[$0.tuyaID] ?? $0) }
        }
    }

    func refreshed(_ device: SmartHomeState) async throws -> SmartHomeState { device }
    func send(_ command: SmartHomeCommand, to device: SmartHomeState) async throws {}
}

/// El robot obedece sin salir del iPhone y, si se le manda a la base, tarda un poco en llegar.
private actor DemoVacuums: VacuumServing {
    private var listing = DemoData.vacuumListing()
    /// Habitaciones de la última orden, si ha habido alguna.
    private var rooms: Set<VacuumMap.Room.ID>?

    init() {
        #if DEBUG
        if !VacuumMapMonitor.launchSelection.isEmpty { listing.state[.state] = 13 }
        #endif
    }

    func signIn(with credentials: DreameCredentials) {}

    func robots() async throws -> [VacuumListing] {
        try await Task.sleep(for: .seconds(0.6))
        return [listing]
    }

    func map(of robot: VacuumState) async throws -> VacuumMap {
        try await Task.sleep(for: .seconds(0.5))
        var map = try VacuumMapDecoder.map(from: DemoData.vacuumMap)
        if let rooms {
            map.activeRooms = rooms
            map.path = []
        }
        if [.docked, .charging].contains(listing.state.activity) || rooms != nil { map.robot = map.base }
        return map
    }

    func send(_ command: VacuumCommand, to robot: VacuumState) {
        listing.state = robot.applying(command)
        if case .clean(let tasks) = command { rooms = Set(tasks.map(\.room)) }
        if command == .start, robot.activity != .paused { rooms = [] }
        guard command == .dock else { return }
        Task {
            try? await Task.sleep(for: .seconds(8))
            if listing.state.activity == .returning { listing.state[.state] = 6 }
        }
    }
}

/// La antena contesta por las dos vías y sus números se mueven como si alguien la estuviera usando.
private actor DemoStarlink: StarlinkServing {
    private var step = 0

    func reading(of dish: StarlinkState?, via route: StarlinkRoute) async throws -> StarlinkReading {
        try await Task.sleep(for: .seconds(route == .local ? 0.1 : 0.6))
        step += route == .local ? 2 : 15
        return StarlinkReading(
            dishID: "demo-antena", routerID: "demo-router", route: route, status: DemoData.starlinkStatus(step: step)
        )
    }

    func history(of dish: StarlinkState, via route: StarlinkRoute) -> StarlinkHistory {
        DemoData.starlinkHistory(step: step)
    }

    func skyMap(of dish: StarlinkState, via route: StarlinkRoute) -> StarlinkSkyMap { DemoData.starlinkSkyMap() }

    func wifi(of dish: StarlinkState, via route: StarlinkRoute) -> StarlinkWifi { DemoData.starlinkWifi(step: step) }

    func signIn(with session: StarlinkSession) {}
    func dishes() -> [StarlinkListing] { [StarlinkListing(dishID: "demo-antena", routerID: "demo-router")] }
    func plan(of dish: StarlinkState) -> StarlinkPlan { DemoData.starlinkPlan() }
}

/// En la demo se está siempre en casa.
private final class DemoNetwork: NetworkMonitoring {
    var onChange: (() -> Void)?
}

private struct DemoSecrets: SecretStoring {
    func read(_ name: String) -> String? {
        let email = "ana@ejemplo.com"
        return switch name {
        case DreameSession.secretName:
            DreameSession(email: email, region: .eu, accessToken: "", expiresAt: .distantFuture).secret
        case StarlinkSession.secretName:
            StarlinkSession(cookies: [:], email: email).secret
        default:
            "sk-EU-demo"
        }
    }

    func save(_ secret: String?, as name: String) {}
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
    @ObservationIgnored var onFirmwareVersion: ((UUID, String) -> Void)?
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

    func reconnect(to id: UUID) {
        connections[id] = nil
        connect(to: id)
    }

    func disconnect(from id: UUID) { connections[id] = nil }
}

/// Todo equipo está en línea por su ruta preferida, con VNC cerrado para ver ese caso.
private struct DemoHostChecker: HostChecking {
    func check(_ host: RemoteHost) async -> HostStatus {
        try? await Task.sleep(for: .seconds(0.7))
        let ports = host.services.map { ($0.port, $0.kind == .vnc ? HostStatus.PortState.closed : .open) }
        guard let route = host.endpoints.first?.route else { return HostStatus() }
        return HostStatus(
            route: route,
            latency: route == .tailscale ? 0.014 : 0.003,
            ports: Dictionary(ports) { first, _ in first }
        )
    }
}

@Observable
private final class DemoLocalNetwork: LocalNetworkBrowsing {
    private(set) var status: LocalNetworkStatus = .browsing
    private(set) var hosts: [NearbyHost] = []

    @ObservationIgnored private var search: Task<Void, Never>?

    func start() {
        stop()
        hosts = []
        search = Task { [weak self] in
            for (host, _) in DemoData.nearbyHosts {
                try? await Task.sleep(for: .seconds(0.6))
                guard !Task.isCancelled else { return }
                self?.hosts.append(host)
            }
        }
    }

    func stop() { search?.cancel() }

    func resolveAddress(of host: NearbyHost) async -> String? {
        DemoData.nearbyHosts.first { $0.host == host }?.address
    }
}
