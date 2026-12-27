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
    /// Por qué no se ha podido leer la batería que apunta el iPad.
    private(set) var batteryIssues: [Device.ID: String] = [:]
    /// La última consulta ha fallado porque no hay internet: lo que se ve puede estar anticuado.
    private(set) var isOffline = false
    private(set) var isDemo: Bool
    /// Fallo al leer o guardar la biblioteca; la vista lo muestra y lo descarta.
    var storageIssue: String?

    /// Observable para que las vistas cambien de servicio al entrar o salir del modo demo.
    private var services: DockServices
    @ObservationIgnored private let makeServices: @MainActor (_ isDemo: Bool) -> DockServices
    @ObservationIgnored private var lastRefresh: Date?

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
    /// Notificaciones de versiones nuevas.
    var alerts: any UpdateAlerting { services.alerts }

    // MARK: - Consulta

    var isRefreshing: Bool { !busy.isEmpty }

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
            device.update = device.updateSource == current.updateSource ? current.update : nil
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

    func remove(_ id: Device.ID) {
        if let watch = device(id)?.coros?.watch { services.watch.disconnect(from: watch.id) }
        devices.removeAll { $0.id == id }
        issues[id] = nil
        batteryIssues[id] = nil
        persist()
    }

    /// Vincula un reloj encontrado en `Nearby` y empieza a leer su batería. Se lo queda el primer
    /// COROS de la biblioteca que no tenga reloj; si no hay ninguno, se añade uno nuevo.
    func link(_ peripheral: NearbyPeripheral) {
        defer { services.watch.connect(to: peripheral.id) }
        guard linkedDevice(for: peripheral.id) == nil else { return }

        var device = devices.first { $0.type == .corosWatch && $0.coros?.watch == nil }
            ?? Device(type: .corosWatch, name: "COROS Watch")
        var coros = device.coros ?? CorosConfiguration()
        coros.watch = CorosConfiguration.LinkedWatch(id: peripheral.id, name: peripheral.name)
        if coros.model == nil, coros.customNotesURL == nil { coros.model = peripheral.corosModel }
        device.coros = coros
        save(device)
    }

    /// Elige de qué archivo se lee la batería de un iPad, o deja de leerla.
    func setBatteryFile(_ file: BatteryFile?, for id: Device.ID) async {
        batteryIssues[id] = nil
        edit(id) { device in
            if device.batteryFile?.name != file?.name { device.battery = nil }
            device.batteryFile = file
        }
        await readBatteryFile(of: id)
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
            async let batteries: Void = readBatteryFiles()
            await refresh(devices.filter { $0.type == .computer })
            await batteries
        } else {
            await refreshAll()
        }
    }

    /// Con la app cerrada solo se mira si han salido versiones nuevas: nada de Bluetooth ni de red local.
    func checkForUpdatesInBackground() async {
        await services.alerts.refreshPermission()
        // Se pide ya la siguiente, por si iOS corta esta a medias.
        services.alerts.scheduleNextCheck()
        syncLocalDevice()
        await withTaskGroup(of: Void.self) { group in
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
            for device in devices {
                group.addTask { await self.refresh(device.id) }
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
            async let battery: Void = readBatteryFile(of: id)
            await checkUpdate(id)
            await battery
        case .corosWatch:
            readWatchBattery(of: device)
            await checkUpdate(id)
        case .computer:
            await checkHost(id)
        }
    }

    /// Conecta con el reloj vinculado, salvo que eso hiciera que iOS pidiera permiso sin que el
    /// usuario haya tocado nada, como al restaurar una copia en otro iPhone.
    private func readWatchBattery(of device: Device) {
        guard let watch = device.coros?.watch, !services.watch.wouldAskForPermission else { return }
        services.watch.connect(to: watch.id)
    }

    private func readBatteryFiles() async {
        for device in devices { await readBatteryFile(of: device.id) }
    }

    /// Lee la batería que ha apuntado el iPad. Si falla, se conserva la última lectura.
    private func readBatteryFile(of id: Device.ID) async {
        guard let file = device(id)?.batteryFile else { return }
        let result: Result<BatteryInfo, any Error>
        do {
            result = .success(try await services.batteryFiles.battery(in: file))
        } catch {
            result = .failure(error)
        }

        // Si han elegido otro archivo mientras tanto, la lectura es del anterior.
        guard device(id)?.batteryFile == file else { return await readBatteryFile(of: id) }
        switch result {
        case .success(let battery):
            batteryIssues[id] = nil
            edit(id) { $0.battery = battery }
        case .failure(let error):
            batteryIssues[id] = error.localizedDescription
        }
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
            if let alert = device(id)?.alert(since: current.update) { await services.alerts.send(alert) }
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
        guard let id = linkedDevice(for: peripheral)?.id else { return }
        edit(id) { $0.battery = BatteryInfo(level: level) }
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
        batteryIssues = [:]
        isOffline = false
        lastRefresh = nil
        do {
            devices = try services.store.load() ?? Self.starterDevices
        } catch {
            devices = Self.starterDevices
            storageIssue = "No se ha podido leer la biblioteca guardada, así que empiezas con una nueva. "
                + "Hay una copia de la anterior junto a los datos de la app."
        }
        services.local.onBatteryChange = { [weak self] in self?.syncLocalDevice() }
        services.watch.onBatteryLevel = { [weak self] peripheral, level in self?.recordBattery(level, from: peripheral) }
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
