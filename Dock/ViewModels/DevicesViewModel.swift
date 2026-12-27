import Foundation
import Observation

/// Biblioteca de dispositivos: los carga, los guarda y coordina las comprobaciones.
@MainActor
@Observable
final class DevicesViewModel {
    private(set) var devices: [Device] = []
    /// Dispositivos con una comprobación en curso.
    private(set) var busy: Set<Device.ID> = []
    /// Último fallo de cada dispositivo, hasta que una comprobación sale bien.
    private(set) var issues: [Device.ID: String] = [:]
    /// La última consulta ha fallado porque no hay internet: lo que se ve puede estar anticuado.
    private(set) var isOffline = false
    private(set) var isDemo: Bool
    /// Hay una clave de Smart Life guardada.
    private(set) var isSmartHomeConnected = false
    /// Por qué ha fallado la última lectura de los aparatos de casa: lo que se ve puede estar anticuado.
    private(set) var smartHomeIssue: String?
    /// Fallo al leer o guardar la biblioteca; la vista lo muestra y lo descarta.
    var storageIssue: String?

    /// Observable para que las vistas cambien de servicio al entrar o salir del modo demo.
    private var services: DockServices
    @ObservationIgnored private let makeServices: @MainActor (_ isDemo: Bool) -> DockServices
    @ObservationIgnored private var lastRefresh: Date?
    /// Lo que se ha querido vincular sin saber todavía si es un reloj.
    @ObservationIgnored private var unprovenWatches: [UUID: NearbyPeripheral] = [:]
    /// Cuándo se cumplió la última orden de cada aparato: una lectura empezada antes ya no vale. Mientras
    /// la orden está en camino, no vale ninguna.
    @ObservationIgnored private var lastCommands: [Device.ID: Date] = [:]
    @ObservationIgnored private var pendingCommands: [Device.ID: PendingCommand] = [:]
    /// Lo que se espera tras una orden para volver a leer el aparato, que tarda un poco en contarlo.
    @ObservationIgnored var confirmationDelay: Duration = .seconds(3)

    init(isDemo: Bool, makeServices: @escaping @MainActor (_ isDemo: Bool) -> DockServices) {
        self.isDemo = isDemo
        self.makeServices = makeServices
        services = makeServices(isDemo)
        load()
    }

    /// Relojes cercanos y conexión con los vinculados.
    var watch: any WatchBluetoothService { services.watch }
    /// Equipos que se anuncian en la red local.
    var localNetwork: any LocalNetworkBrowsing { services.localNetwork }
    /// Notificaciones de versiones nuevas y de aparatos desconectados.
    var alerts: any DeviceAlerting { services.alerts }

    // MARK: - Consulta

    var isRefreshing: Bool { !busy.isEmpty }

    var pendingUpdates: [Device] { devices.filter(\.hasPendingUpdate) }

    func device(_ id: Device.ID) -> Device? {
        devices.first { $0.id == id }
    }

    /// Si el dispositivo está al alcance, o `nil` si Dock no tiene forma de saberlo.
    func isOnline(_ device: Device) -> Bool? {
        switch device.type {
        case .iPhone: true
        case .iPad: nil
        case .corosWatch: device.coros?.watch.map { services.watch.connection(to: $0.id) == .connected }
        case .computer: device.host?.status?.isOnline
        case .smartHome: device.home?.isOnline
        }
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

    // MARK: - Edición

    /// Añade el dispositivo o sustituye al que tenga su mismo `id`.
    ///
    /// De un dispositivo que ya existe solo se toma lo que edita el usuario: sus lecturas pueden
    /// haber cambiado mientras el formulario estaba abierto. Y si ahora apunta a otro modelo,
    /// dirección o reloj, se olvidan, porque eran del anterior.
    func save(_ edited: Device) {
        var device = edited.cleanedUp()
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            let current = devices[index]
            let keepsWatch = device.coros?.watch == current.coros?.watch
            device.battery = keepsWatch ? current.battery : nil
            // Lo que dice el reloj de sí mismo vale más que lo que estuviera escrito en el formulario.
            device.coros?.reportedVersion = keepsWatch ? current.coros?.reportedVersion : nil
            device.installedVersion = device.coros?.reportedVersion ?? device.installedVersion
            device.update = device.updateSource == current.updateSource ? current.update : nil
            // De un aparato de casa solo se edita qué es.
            if let kind = device.home?.kind {
                device.home = current.home
                device.home?.kind = kind
            }
            if let host = device.host {
                device.host?.status = current.host?.hasSameTargets(as: host) == true ? current.host?.status : nil
            }
            if !keepsWatch, let watch = current.coros?.watch { services.watch.disconnect(from: watch.id) }
            devices[index] = device
        } else {
            devices.append(device)
        }
        issues[device.id] = nil
        persist()
    }

    /// Da por instalada la última versión publicada.
    func markAsUpdated(_ id: Device.ID) {
        edit(id) { $0.installedVersion = $0.confirmableVersion ?? $0.installedVersion }
    }

    func remove(_ id: Device.ID) {
        if let watch = device(id)?.coros?.watch { services.watch.disconnect(from: watch.id) }
        devices.removeAll { $0.id == id }
        issues[id] = nil
        persist()
    }

    /// Vincula un reloj encontrado en `Nearby` y empieza a leer su batería.
    ///
    /// Si no es un COROS ni anuncia su batería, no se guarda hasta que llega la primera lectura: unos
    /// auriculares o un iPad no la dan, y acabarían en la biblioteca como si fueran un reloj.
    func link(_ peripheral: NearbyPeripheral) {
        if peripheral.isCoros || peripheral.hasBatteryService {
            addWatch(peripheral)
        } else {
            unprovenWatches[peripheral.id] = peripheral
        }
        services.watch.connect(to: peripheral.id)
    }

    /// Se lo queda el primer COROS de la biblioteca que no tenga reloj; si no hay ninguno, se añade uno.
    private func addWatch(_ peripheral: NearbyPeripheral) {
        guard linkedDevice(for: peripheral.id) == nil else { return }

        var device = devices.first { $0.type == .corosWatch && $0.coros?.watch == nil }
            ?? Device(type: .corosWatch, name: "COROS Watch")
        var coros = device.coros ?? CorosConfiguration()
        coros.watch = CorosConfiguration.LinkedWatch(id: peripheral.id, name: peripheral.name)
        if coros.model == nil, coros.customNotesURL == nil { coros.model = peripheral.corosModel }
        device.coros = coros
        save(device)
    }

    /// Cambia la ruta preferida de un ordenador y vuelve a comprobarlo.
    func setPriority(_ priority: RemoteHost.Priority, for id: Device.ID) async {
        edit(id) { $0.host?.priority = priority }
        await refresh(id)
    }

    func linkedDevice(for peripheral: UUID) -> Device? {
        devices.first { $0.coros?.watch?.id == peripheral }
    }

    /// Cambia entre los datos de demostración y la biblioteca real, que se conserva intacta.
    func setDemo(_ isDemo: Bool) async {
        guard isDemo != self.isDemo else { return }
        services.watch.stopScan()
        services.localNetwork.stop()
        for watch in devices.compactMap(\.coros?.watch) { services.watch.disconnect(from: watch.id) }
        self.isDemo = isDemo
        services = makeServices(isDemo)
        load()
        await refreshAll()
    }

    // MARK: - Comprobaciones

    /// Al pasar a primer plano: las baterías y los ordenadores, siempre; las actualizaciones, solo si
    /// ha pasado un rato.
    func becomeActive(now: Date = .now) async {
        await services.alerts.refreshPermission()
        if let lastRefresh, now.timeIntervalSince(lastRefresh) < 15 * 60 {
            syncLocalDevice()
            for device in devices { readWatchBattery(of: device) }
            await refresh(devices.filter { $0.type == .computer || $0.type == .smartHome })
        } else {
            await refreshAll()
        }
    }

    /// Pide a iOS la próxima comprobación con la app cerrada.
    func scheduleNextCheck() {
        let watchesHome = devices.contains(where: \.wantsConnectionAlerts)
        services.alerts.scheduleCheck(at: CheckSchedule.nextCheck(after: .now, watchingHome: watchesHome))
    }

    /// Con la app cerrada solo se mira si han salido versiones nuevas y si los aparatos de casa siguen
    /// conectados: nada de Bluetooth ni de red local.
    func checkInBackground() async {
        await services.alerts.refreshPermission()
        // Se pide ya la siguiente, por si iOS corta esta a medias.
        scheduleNextCheck()
        syncLocalDevice()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.checkConnections() }
            for device in devices {
                group.addTask { await self.checkUpdate(device.id) }
            }
        }
    }

    func refreshAll() async {
        await refresh(devices)
        // Sin conexión no cuenta como comprobado: se reintenta la próxima vez que se abra la app.
        lastRefresh = isOffline ? nil : .now
    }

    /// Comprueba todo al deslizar hacia abajo. SwiftUI puede cancelar la tarea de `refreshable` cuando
    /// la vista se redibuja, y eso cortaría las descargas a medias: por eso va en una tarea propia.
    func pullToRefresh() async {
        await Task { await refreshAll() }.value
    }

    private func refresh(_ devices: [Device]) async {
        await withTaskGroup(of: Void.self) { group in
            for device in devices where device.type != .smartHome {
                group.addTask { await self.refresh(device.id) }
            }
            // Los de casa van todos en una consulta.
            if devices.contains(where: { $0.type == .smartHome }) {
                group.addTask { await self.refreshSmartHome() }
            }
        }
    }

    func refresh(_ id: Device.ID) async {
        guard let device = device(id), busy.insert(id).inserted else { return }
        defer { busy.remove(id) }

        switch device.type {
        case .iPhone:
            syncLocalDevice()
            await checkUpdate(id)
        case .iPad:
            await checkUpdate(id)
        case .corosWatch:
            readWatchBattery(of: device)
            await checkUpdate(id)
        case .computer:
            await checkHost(id)
        case .smartHome:
            await checkSmartHome(id)
        }
    }

    /// Conecta con el reloj vinculado, salvo que eso hiciera que iOS pidiera permiso sin que el
    /// usuario haya tocado nada, como al restaurar una copia en otro iPhone.
    private func readWatchBattery(of device: Device) {
        guard let watch = device.coros?.watch, !services.watch.wouldAskForPermission else { return }
        services.watch.connect(to: watch.id)
    }

    private func checkHost(_ id: Device.ID) async {
        guard let host = device(id)?.host, !host.endpoints.isEmpty else { return }
        let status = await services.hosts.check(host)
        guard let current = device(id)?.host else { return }
        // Si han editado el equipo mientras tanto, el resultado es de la configuración anterior.
        guard current.hasSameTargets(as: host) else { return await checkHost(id) }
        issues[id] = status.isLocalNetworkDenied && !status.isOnline
            ? "Dock no tiene permiso para usar la red local. Actívalo en Ajustes → Apps → Dock."
            : nil
        edit(id) { $0.host?.status = status }
    }

    private func checkUpdate(_ id: Device.ID) async {
        guard let source = device(id)?.updateSource else { return }
        let result: Result<(modelName: String?, update: UpdateInfo), any Error>
        do {
            result = .success(try await latestUpdate(from: source))
        } catch {
            result = .failure(error)
        }

        guard let current = device(id) else { return }
        // Si han cambiado el modelo mientras tanto, la respuesta, buena o mala, es del anterior.
        guard current.updateSource == source else { return await checkUpdate(id) }

        switch result {
        case .success(let latest):
            issues[id] = nil
            isOffline = false
            edit(id) { device in
                device.modelName = device.modelName ?? latest.modelName
                device.update = latest.update
            }
            if let alert = device(id)?.updateAlert(since: current.update) { await services.alerts.send(alert) }
        case .failure(let error):
            issues[id] = error.localizedDescription
            isOffline = (error as? ServiceError) == .offline
        }
    }

    private func latestUpdate(from source: UpdateSource) async throws -> (modelName: String?, update: UpdateInfo) {
        switch source {
        case .apple(let identifier):
            let release = try await services.appleUpdates.latestRelease(for: identifier)
            return (release.modelName, release.update)
        case .coros(let notes):
            return (nil, try await services.corosFirmware.latestFirmware(at: notes))
        }
    }

    /// Guarda la lectura con su hora: es lo que se enseña cuando el reloj no está al alcance.
    private func recordBattery(_ level: Int, from peripheral: UUID) {
        if let found = unprovenWatches.removeValue(forKey: peripheral) { addWatch(found) }
        guard let id = linkedDevice(for: peripheral)?.id else { return }
        edit(id) { $0.battery = BatteryInfo(level: level) }
    }

    /// Un reloj recién actualizado se vuelve a conectar y dice su versión nueva: la ficha se pone al día sola.
    private func recordFirmware(_ version: String, from peripheral: UUID) {
        guard let id = linkedDevice(for: peripheral)?.id else { return }
        edit(id) { device in
            device.coros?.reportedVersion = version
            device.installedVersion = version
        }
    }

    /// Copia al iPhone de la lista lo que el sistema dice de él ahora mismo.
    private func syncLocalDevice() {
        guard let id = devices.first(where: { $0.type == .iPhone })?.id else { return }
        let snapshot = services.local.snapshot()
        edit(id) { device in
            if device.modelIdentifier != snapshot.modelIdentifier {
                device.modelIdentifier = snapshot.modelIdentifier
                device.modelName = nil
                device.update = nil
            }
            device.installedVersion = snapshot.systemVersion
            device.battery = snapshot.battery ?? device.battery
        }
    }

    // MARK: - Smart Life

    /// Nombre de la clave en el llavero.
    nonisolated static let smartHomeKey = "tuya-api-key"

    /// Guarda la clave si funciona y añade los aparatos de la cuenta. Devuelve cuántos hay.
    func connectSmartHome(key: String) async throws -> Int {
        let previous = services.secrets.read(Self.smartHomeKey)
        try services.secrets.save(key.trimmingCharacters(in: .whitespacesAndNewlines), as: Self.smartHomeKey)
        do {
            return try await syncSmartHome()
        } catch {
            try? services.secrets.save(previous, as: Self.smartHomeKey)
            throw error
        }
    }

    /// Añade los aparatos nuevos de la cuenta y actualiza los demás. Devuelve cuántos hay.
    func syncSmartHome() async throws -> Int {
        let started = Date.now
        let listings = try await services.smartHome.devices(known: devices.compactMap(\.home))
        isSmartHomeConnected = true
        smartHomeIssue = nil
        apply(listings, readSince: started)
        let known = Set(devices.compactMap(\.home?.tuyaID))
        for listing in listings where !known.contains(listing.state.tuyaID) {
            // En Smart Life es habitual escribirlos en minúsculas.
            let name = listing.name.prefix(1).localizedUppercase + listing.name.dropFirst()
            save(Device(type: .smartHome, name: name, home: listing.state))
        }
        return listings.count
    }

    /// Olvida la clave y quita los aparatos de la cuenta.
    func disconnectSmartHome() throws {
        try services.secrets.save(nil, as: Self.smartHomeKey)
        isSmartHomeConnected = false
        smartHomeIssue = nil
        for device in devices where device.type == .smartHome { remove(device.id) }
    }

    /// Comprueba que la clave guardada sigue funcionando. Devuelve cuántos aparatos hay en la cuenta.
    func testSmartHome() async throws -> Int {
        try await services.smartHome.connections().count
    }

    /// Orden que ya se ve en pantalla pero todavía no se ha mandado.
    private struct PendingCommand {
        /// Estado al que se vuelve si la orden falla.
        let before: SmartHomeState
        var command: SmartHomeCommand = [:]
        var task: Task<Void, Never>?
    }

    /// Da una orden a un aparato. Se ve hecha al momento y, si falla, vuelve lo que había.
    ///
    /// `settling` es cuánto se espera por si llegan más: arrastrar el brillo o subir tres grados seguidos
    /// acaba en una sola petición.
    @discardableResult
    func control(
        _ id: Device.ID, settling: Duration = .zero, _ command: (SmartHomeState) -> SmartHomeCommand?
    ) -> Task<Void, Never>? {
        guard let index = devices.firstIndex(where: { $0.id == id }), let home = devices[index].home,
              let command = command(home)
        else { return nil }
        issues[id] = nil
        lastCommands[id] = .distantFuture
        // Sin guardar todavía: mientras se arrastra el brillo, esto pasa muchas veces por segundo.
        devices[index].home = home.applying(command)

        var pending = pendingCommands[id] ?? PendingCommand(before: home)
        pending.command.merge(command) { _, new in new }
        pending.task?.cancel()
        pending.task = Task {
            try? await Task.sleep(for: settling)
            if !Task.isCancelled { await sendPendingCommand(to: id) }
        }
        pendingCommands[id] = pending
        return pending.task
    }

    private func sendPendingCommand(to id: Device.ID) async {
        guard let pending = pendingCommands.removeValue(forKey: id) else { return }
        do {
            try await services.smartHome.send(pending.command, to: pending.before)
        } catch {
            edit(id) { device in
                // Si después ha llegado otra orden para la misma propiedad, vale la última.
                for (code, value) in pending.command where device.home?.values[code] == value {
                    device.home?.values[code] = pending.before.values[code]
                }
            }
            issues[id] = error.localizedDescription
            if pendingCommands[id] == nil { lastCommands[id] = .now }
            return
        }
        persist()
        guard pendingCommands[id] == nil else { return }

        let sent = Date.now
        lastCommands[id] = sent
        try? await Task.sleep(for: confirmationDelay)
        guard lastCommands[id] == sent, let home = device(id)?.home,
              let state = try? await services.smartHome.refreshed(home), lastCommands[id] == sent
        else { return }
        edit(id) { $0.home = state }
    }

    private func refreshSmartHome() async {
        let ids = devices.filter { $0.type == .smartHome }.map(\.id).filter { busy.insert($0).inserted }
        defer { busy.subtract(ids) }
        let started = Date.now
        do {
            let listings = try await services.smartHome.devices(known: devices.compactMap(\.home))
            let before = devices
            apply(listings, readSince: started)
            await warnAboutDisconnections(since: before)
            smartHomeIssue = nil
        } catch {
            smartHomeIssue = error.localizedDescription
            for id in ids { issues[id] = error.localizedDescription }
        }
    }

    private func checkSmartHome(_ id: Device.ID) async {
        guard let home = device(id)?.home else { return }
        let started = Date.now
        do {
            let state = try await services.smartHome.refreshed(home)
            guard lastCommands[id] ?? .distantPast < started else { return }
            issues[id] = nil
            let before = devices
            edit(id) { $0.home = state }
            await warnAboutDisconnections(since: before)
        } catch {
            issues[id] = error.localizedDescription
        }
    }

    /// Mira con una sola consulta si los aparatos de casa siguen conectados. Si falla no se sabe nada nuevo,
    /// así que no se avisa: puede que quien no tenga internet sea el iPhone.
    private func checkConnections() async {
        guard devices.contains(where: { $0.type == .smartHome }),
              let connections = try? await services.smartHome.connections()
        else { return }
        let before = devices
        for device in before {
            guard let home = device.home, let isOnline = connections[home.tuyaID] else { continue }
            edit(device.id) { $0.home?.isOnline = isOnline }
        }
        await warnAboutDisconnections(since: before)
    }

    private func warnAboutDisconnections(since before: [Device]) async {
        if let alert = devices.disconnectionAlert(since: before) { await services.alerts.send(alert) }
    }

    /// Actualiza los aparatos que ya están en la biblioteca con lo que ha contestado la nube.
    private func apply(_ listings: [SmartHomeListing], readSince started: Date) {
        let states = Dictionary(listings.map { ($0.state.tuyaID, $0.state) }) { first, _ in first }
        for device in devices {
            guard let home = device.home, lastCommands[device.id] ?? .distantPast < started else { continue }
            if let state = states[home.tuyaID] {
                issues[device.id] = nil
                edit(device.id) { $0.home = state }
            } else {
                issues[device.id] = SmartHomeError.deviceNotFound.localizedDescription
                edit(device.id) { $0.home?.isOnline = false }
            }
        }
    }

    // MARK: - Persistencia

    /// Dispositivos de la primera ejecución: el iPhone se rellena solo y los demás se configuran.
    private static var starterDevices: [Device] {
        [
            Device(type: .iPhone, name: "Mi iPhone"),
            Device(type: .iPad, name: "Mi iPad mini"),
            Device(type: .corosWatch, name: "COROS PACE 3", coros: CorosConfiguration(model: .pace3))
        ]
    }

    private func load() {
        busy = []
        issues = [:]
        isOffline = false
        lastRefresh = nil
        unprovenWatches = [:]
        lastCommands = [:]
        pendingCommands.values.forEach { $0.task?.cancel() }
        pendingCommands = [:]
        isSmartHomeConnected = services.secrets.read(Self.smartHomeKey) != nil
        smartHomeIssue = nil
        do {
            devices = try services.store.load() ?? Self.starterDevices
        } catch {
            devices = Self.starterDevices
            storageIssue = "No se ha podido leer la biblioteca guardada, así que empiezas con una nueva. "
                + "Hay una copia de la anterior junto a los datos de la app."
        }
        services.local.onBatteryChange = { [weak self] in self?.syncLocalDevice() }
        services.watch.onBatteryLevel = { [weak self] peripheral, level in self?.recordBattery(level, from: peripheral) }
        services.watch.onFirmwareVersion = { [weak self] peripheral, version in
            self?.recordFirmware(version, from: peripheral)
        }
        syncLocalDevice()
    }

    private func edit(_ id: Device.ID, _ change: (inout Device) -> Void) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        var device = devices[index]
        change(&device)
        guard device != devices[index] else { return }
        devices[index] = device
        persist()
    }

    private func persist() {
        do {
            try services.store.save(devices)
        } catch {
            storageIssue = "No se han podido guardar los cambios: \(error.localizedDescription)"
        }
    }
}
