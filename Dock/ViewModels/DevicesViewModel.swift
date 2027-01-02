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
    /// Email de la cuenta de Dreamehome en la que se ha entrado.
    private(set) var dreameAccount: String?
    /// Lo mismo que `smartHomeIssue`, con los robots.
    private(set) var vacuumIssue: String?
    /// La sesión guardada ya no sirve: hay que volver a poner la contraseña.
    var isDreameSessionExpired: Bool { vacuumIssue == DreameError.expiredSession.localizedDescription }
    /// Cuenta de Starlink en la que se ha entrado: su email, si lo ha dicho.
    private(set) var starlinkAccount: String?
    /// La sesión de Starlink ya no sirve: desde fuera de casa no se ve nada hasta volver a entrar.
    private(set) var isStarlinkSessionExpired = false
    /// Aparatos de casa a los que no se ha podido llegar en la última lectura.
    private var unreachable: Set<Device.ID> = []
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
    /// Última orden de cada robot: si llega otra, la anterior ya no tiene nada que decir.
    @ObservationIgnored private var vacuumCommands: [Device.ID: UUID] = [:]
    /// Lo que se espera tras una orden para volver a leer el aparato, que tarda un poco en contarlo.
    @ObservationIgnored var confirmationDelay: Duration = .seconds(3)
    /// Lo que se espera para volver a intentar una lectura que se ha cortado.
    @ObservationIgnored var retryDelay: Duration = .seconds(1)
    /// Lo que se espera tras un cambio de red, que suele llegar a trompicones.
    @ObservationIgnored var networkSettling: Duration = .seconds(1)
    @ObservationIgnored private var networkCheck: Task<Void, Never>?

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
    /// Antenas de Starlink.
    var starlink: any StarlinkServing { services.starlink }

    // MARK: - Consulta

    var isRefreshing: Bool { !busy.isEmpty }

    var pendingUpdates: [Device] { devices.filter(\.hasPendingUpdate) }

    func device(_ id: Device.ID) -> Device? {
        devices.first { $0.id == id }
    }

    /// Lo que dice el punto de un dispositivo, o `nil` si no tiene ninguna conexión que comprobar: un iPad,
    /// un reloj sin vincular o un ordenador sin dirección.
    func connection(of device: Device) -> DeviceConnection? {
        if unreachable.contains(device.id) { return .offline }
        switch device.type {
        case .iPhone:
            return .online
        case .iPad:
            return nil
        case .corosWatch:
            return device.coros?.watch.map(connection)
        case .computer:
            guard let host = device.host, !host.endpoints.isEmpty else { return nil }
            return host.status.map { $0.isOnline ? .online : .offline } ?? .connecting
        case .smartHome:
            return device.home.map { $0.isOnline && !$0.hasFault ? .online : .offline }
        case .vacuum:
            return device.vacuum.map { $0.isOnline && $0.activity != .error ? .online : .offline }
        case .starlink:
            return device.starlink.map { $0.lastSeen == nil ? .connecting : $0.isOnline ? .online : .offline }
        }
    }

    private func connection(with linked: CorosConfiguration.LinkedWatch) -> DeviceConnection {
        switch watch.connection(to: linked.id) {
        case .connected:
            return .online
        case .outOfRange, .failed:
            return .offline
        case .connecting, .disconnected:
            // Con el Bluetooth apagado o sin permiso para usarlo, no hay nada que esperar.
            let canConnect = [.idle, .starting, .ready].contains(watch.status) && !watch.wouldAskForPermission
            return canConnect ? .connecting : .offline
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
            // De un aparato de casa solo se edita qué es, y de un robot o una antena, nada más que el nombre.
            if let kind = device.home?.kind {
                device.home = current.home
                device.home?.kind = kind
            }
            device.vacuum = current.vacuum
            device.starlink = current.starlink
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

    /// Pone un dispositivo en el sitio de otro, como los iconos de la pantalla de inicio.
    func move(_ id: Device.ID, to target: Device.ID) {
        guard id != target, let from = devices.firstIndex(where: { $0.id == id }),
              let to = devices.firstIndex(where: { $0.id == target })
        else { return }
        var reordered = devices
        reordered.insert(reordered.remove(at: from), at: to)
        devices = reordered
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
        unreachable.remove(id)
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
            await refresh(devices.filter { $0.type == .computer || $0.type.isAtHome })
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
            for device in devices where device.type != .smartHome && device.type != .vacuum {
                group.addTask { await self.refresh(device.id) }
            }
            // Estos van todos los de cada cuenta en una consulta.
            if devices.contains(where: { $0.type == .smartHome }) {
                group.addTask { await self.refreshSmartHome() }
            }
            if devices.contains(where: { $0.type == .vacuum }) {
                group.addTask { await self.refreshVacuums() }
            }
        }
    }

    func refresh(_ id: Device.ID) async {
        guard let device = device(id) else { return }
        // La nube de Dreame da todos los robots a la vez, aunque solo interese uno.
        if device.type == .vacuum { return await refreshVacuums() }
        guard busy.insert(id).inserted else { return }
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
        case .vacuum:
            break
        case .starlink:
            await checkStarlink(id)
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
            save(Device(type: .smartHome, name: Self.capitalized(listing.name), home: listing.state))
        }
        return listings.count
    }

    /// En las apps de casa es habitual escribir los nombres en minúsculas.
    private static func capitalized(_ name: String) -> String {
        name.prefix(1).localizedUppercase + name.dropFirst()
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
        try await services.smartHome.deviceCount()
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
        record(nil, for: id)
        edit(id) { $0.home = state }
    }

    private func refreshSmartHome() async {
        smartHomeIssue = await readAll(.smartHome) { started in
            apply(try await services.smartHome.devices(known: devices.compactMap(\.home)), readSince: started)
        }
    }

    /// Lee de una vez todos los dispositivos de una cuenta. Devuelve por qué ha fallado, si ha fallado.
    private func readAll(_ type: DeviceType, _ read: (_ started: Date) async throws -> Void) async -> String? {
        let ids = devices.filter { $0.type == type }.map(\.id).filter { busy.insert($0).inserted }
        defer { busy.subtract(ids) }
        do {
            try await retrying { try await read(.now) }
            return nil
        } catch {
            for id in ids { record(error, for: id) }
            return error.localizedDescription
        }
    }

    /// Al volver a la app, iOS corta las conexiones que se quedaron a medias. Eso no es estar sin internet:
    /// se prueba otra vez antes de poner nada en rojo.
    private func retrying<Value>(_ read: () async throws -> Value) async throws -> Value {
        do {
            return try await read()
        } catch let error as ServiceError where error == .offline || error == .connectionFailed {
            try? await Task.sleep(for: retryDelay)
            return try await read()
        }
    }

    /// Apunta cómo ha ido la lectura de un aparato de casa. Si ha fallado, se sigue viendo lo último que se
    /// supo, pero con el punto en rojo.
    private func record(_ error: (any Error)?, for id: Device.ID) {
        issues[id] = error?.localizedDescription
        if error == nil { unreachable.remove(id) } else { unreachable.insert(id) }
    }

    private func checkSmartHome(_ id: Device.ID) async {
        guard let home = device(id)?.home else { return }
        let started = Date.now
        do {
            let state = try await retrying { try await services.smartHome.refreshed(home) }
            guard lastCommands[id] ?? .distantPast < started else { return }
            record(nil, for: id)
            edit(id) { $0.home = state }
        } catch {
            record(error, for: id)
        }
    }

    /// Actualiza los aparatos que ya están en la biblioteca con lo que ha contestado la nube.
    private func apply(_ listings: [SmartHomeListing], readSince started: Date) {
        let states = Dictionary(listings.map { ($0.state.tuyaID, $0.state) }) { first, _ in first }
        for device in devices {
            guard let home = device.home, lastCommands[device.id] ?? .distantPast < started else { continue }
            if let state = states[home.tuyaID] {
                record(nil, for: device.id)
                edit(device.id) { $0.home = state }
            } else {
                record(SmartHomeError.deviceNotFound, for: device.id)
                edit(device.id) { $0.home?.isOnline = false }
            }
        }
    }

    // MARK: - Dreamehome

    /// Entra en la cuenta y añade sus robots. Devuelve cuántos hay.
    func connectDreame(with credentials: DreameCredentials) async throws -> Int {
        try await services.vacuums.signIn(with: credentials)
        dreameAccount = savedDreameAccount
        return try await syncVacuums()
    }

    /// Añade los robots nuevos de la cuenta y actualiza los demás. Devuelve cuántos hay.
    func syncVacuums() async throws -> Int {
        let started = Date.now
        let listings = try await services.vacuums.robots()
        vacuumIssue = nil
        apply(listings, readSince: started)
        let known = Set(devices.compactMap(\.vacuum?.dreameID))
        for listing in listings where !known.contains(listing.state.dreameID) {
            let name = Self.capitalized(listing.name)
            save(Device(type: .vacuum, name: name, modelName: listing.modelName, vacuum: listing.state))
        }
        return listings.count
    }

    /// Comprueba que la sesión sigue funcionando. Devuelve cuántos robots hay en la cuenta.
    func testDreame() async throws -> Int {
        try await services.vacuums.robots().count
    }

    /// Cierra la sesión y quita los robots de la cuenta.
    func disconnectDreame() throws {
        try services.secrets.save(nil, as: DreameSession.secretName)
        dreameAccount = nil
        vacuumIssue = nil
        for device in devices where device.type == .vacuum { remove(device.id) }
    }

    private var savedDreameAccount: String? {
        DreameSession(secret: services.secrets.read(DreameSession.secretName))?.email
    }

    private func refreshVacuums() async {
        vacuumIssue = await readAll(.vacuum) { started in
            apply(try await services.vacuums.robots(), readSince: started)
        }
    }

    /// Actualiza los robots que ya están en la biblioteca con lo que ha contestado la nube.
    private func apply(_ listings: [VacuumListing], readSince started: Date) {
        for device in devices {
            guard let robot = device.vacuum, lastCommands[device.id] ?? .distantPast < started else { continue }
            if let listing = listings.first(where: { $0.state.dreameID == robot.dreameID }) {
                record(nil, for: device.id)
                update(device.id, with: listing.state)
            } else {
                record(DreameError.robotNotFound, for: device.id)
                edit(device.id) { $0.vacuum?.isOnline = false }
            }
        }
    }

    /// Lo que la nube no haya dicho esta vez se queda como estaba.
    private func update(_ id: Device.ID, with state: VacuumState) {
        edit(id) { device in
            let known = device.vacuum
            device.vacuum = state
            device.vacuum?.values.merge(known?.values ?? [:]) { new, _ in new }
            device.vacuum?.lastOnline = state.lastOnline ?? known?.lastOnline
        }
    }

    /// Mapa de la casa de un robot. No se guarda: lo tiene quien lo enseña.
    func vacuumMap(of robot: VacuumState) async -> Result<VacuumMap, any Error> {
        do { return .success(try await services.vacuums.map(of: robot)) } catch { return .failure(error) }
    }

    /// Da una orden a un robot. Se ve hecha al momento y, si falla, vuelve lo que había.
    @discardableResult
    func send(_ command: VacuumCommand, to id: Device.ID) -> Task<Void, Never>? {
        guard let robot = device(id)?.vacuum, robot.allows(command) else { return nil }
        let order = UUID()
        vacuumCommands[id] = order
        issues[id] = nil
        lastCommands[id] = .distantFuture
        edit(id) { $0.vacuum = robot.applying(command) }
        return Task { await deliver(command, to: id, robot: robot, order: order) }
    }

    private func deliver(_ command: VacuumCommand, to id: Device.ID, robot: VacuumState, order: UUID) async {
        var isConfirmed = true
        do {
            try await services.vacuums.send(command, to: robot)
        } catch DreameError.unconfirmed {
            // Suele hacer caso igualmente, así que antes de quejarse se mira si ha cambiado.
            isConfirmed = false
        } catch {
            guard vacuumCommands[id] == order else { return }
            lastCommands[id] = .now
            edit(id) { $0.vacuum = robot }
            issues[id] = error.localizedDescription
            return
        }
        guard vacuumCommands[id] == order else { return }
        lastCommands[id] = .now
        if command != .locate, await hasChanged(id, from: robot, order: order) { isConfirmed = true }
        if !isConfirmed, vacuumCommands[id] == order { issues[id] = DreameError.unconfirmed.localizedDescription }
    }

    /// Vuelve a leer un robot tras una orden y dice si ha cambiado de actividad. Tarda unos segundos en
    /// ponerse en marcha, así que si la primera vez sigue igual se le da otra oportunidad.
    private func hasChanged(_ id: Device.ID, from robot: VacuumState, order: UUID) async -> Bool {
        for isLastChance in [false, true] {
            try? await Task.sleep(for: isLastChance ? confirmationDelay * 3 : confirmationDelay)
            guard vacuumCommands[id] == order else { return true }
            let listings = try? await services.vacuums.robots()
            guard vacuumCommands[id] == order else { return true }
            guard let state = listings?.first(where: { $0.state.dreameID == robot.dreameID })?.state else { continue }
            record(nil, for: id)
            let hasChanged = state.activity != robot.activity
            if hasChanged || isLastChance { update(id, with: state) }
            if hasChanged { return true }
        }
        return false
    }

    // MARK: - Starlink

    /// Busca la antena en la red de casa y la añade. No hace falta cuenta.
    func findStarlink() async throws {
        // La primera vez, iOS puede preguntar si Dock usa la red local, y hasta que se contesta no responde nadie.
        for _ in 0..<2 {
            if let reading = try? await services.starlink.reading(of: nil, via: .local) { return addDish(from: reading) }
            try await Task.sleep(for: retryDelay)
        }
        addDish(from: try await services.starlink.reading(of: nil, via: .local))
    }

    private func addDish(from reading: StarlinkReading) {
        apply(reading, to: addDish(StarlinkListing(dishID: reading.dishID, routerID: reading.routerID)))
    }

    /// Guarda la sesión si funciona y añade las antenas de la cuenta. Devuelve cuántas hay.
    func connectStarlink(with session: StarlinkSession) async throws -> Int {
        try await services.starlink.signIn(with: session)
        starlinkAccount = savedStarlinkAccount
        isStarlinkSessionExpired = false
        let listings = try await services.starlink.dishes()
        for listing in listings { addDish(listing) }
        await refresh(devices.filter { $0.type == .starlink })
        return listings.count
    }

    /// Cierra la sesión. Las antenas se quedan, porque en casa se siguen viendo sin ella.
    func disconnectStarlink() throws {
        try services.secrets.save(nil, as: StarlinkSession.secretName)
        starlinkAccount = nil
        isStarlinkSessionExpired = false
    }

    private var savedStarlinkAccount: String? {
        StarlinkSession(secret: services.secrets.read(StarlinkSession.secretName)).map { $0.email ?? "Conectada" }
    }

    /// Prueba las dos vías, aunque una esté descartada, y dice por qué falla cada una.
    func testStarlink() async -> [(route: StarlinkRoute, error: (any Error)?)] {
        let dish = devices.compactMap(\.starlink).first
        var results: [(route: StarlinkRoute, error: (any Error)?)] = []
        for route in StarlinkAccess.automatic.routes {
            do {
                _ = try await services.starlink.reading(of: dish, via: route)
                results.append((route, nil))
            } catch {
                results.append((route, error))
            }
        }
        return results
    }

    /// Cambia por dónde se pregunta a una antena y lo prueba.
    func setAccess(_ access: StarlinkAccess, for id: Device.ID) async {
        edit(id) { $0.starlink?.access = access }
        await refresh(id)
    }

    /// Antena de la biblioteca con ese identificador; si no está, la añade.
    @discardableResult
    private func addDish(_ listing: StarlinkListing) -> Device.ID {
        if let known = devices.first(where: { $0.starlink?.dishID == listing.dishID }) {
            if known.starlink?.routerID == nil { edit(known.id) { $0.starlink?.routerID = listing.routerID } }
            return known.id
        }
        let dish = StarlinkState(dishID: listing.dishID, routerID: listing.routerID)
        let name = listing.name ?? DeviceType.starlink.title
        let device = Device(type: .starlink, name: name, modelName: dish.model.title, starlink: dish)
        save(device)
        return device.id
    }

    private func checkStarlink(_ id: Device.ID) async {
        guard let dish = device(id)?.starlink else { return }
        do {
            let reading = try await retrying {
                try await services.starlink.reading(of: dish, trying: dish.access.routes)
            }
            // Si han cambiado la vía mientras tanto, la respuesta es de la anterior.
            guard device(id)?.starlink?.access == dish.access else { return await checkStarlink(id) }
            apply(reading, to: id)
        } catch {
            guard device(id)?.starlink?.access == dish.access else { return await checkStarlink(id) }
            starlinkFailed(id, with: error)
        }
    }

    /// Lectura rápida para la ficha abierta. Sigue por la vía que ya funciona y, si deja de hacerlo, prueba todas.
    func pollStarlink(_ id: Device.ID) async {
        guard let dish = device(id)?.starlink, !busy.contains(id) else { return }
        guard let route = dish.route, dish.access.routes.contains(route), !dish.isLost, !unreachable.contains(id),
              let reading = try? await services.starlink.reading(of: dish, via: route)
        else { return await checkStarlink(id) }
        // Pasa cada pocos segundos: no se guarda en el disco.
        if device(id)?.starlink?.access == dish.access { apply(reading, to: id, isSaved: false) }
    }

    /// Apunta si hay más de un router, que cambia la imagen de la ficha.
    func recordWifi(_ wifi: StarlinkWifi, of id: Device.ID) {
        edit(id) { $0.starlink?.hasMesh = wifi.routers.count > 1 }
    }

    private func apply(_ reading: StarlinkReading, to id: Device.ID, isSaved: Bool = true) {
        record(nil, for: id)
        if reading.route == .remote { isStarlinkSessionExpired = false }
        edit(id, isSaved: isSaved) { device in
            device.starlink?.update(with: reading)
            device.modelName = device.starlink?.model.title
        }
    }

    private func starlinkFailed(_ id: Device.ID, with error: any Error) {
        switch error as? StarlinkError {
        case .disconnected(let lastSeen):
            // No es que no se pueda preguntar: Starlink contesta que no la encuentra.
            record(nil, for: id)
            edit(id) { $0.starlink?.lose(lastSeen: lastSeen) }
        case .expiredSession:
            isStarlinkSessionExpired = true
            record(error, for: id)
        default:
            record(error, for: id)
        }
    }

    /// Al llegar a casa o al salir, la antena deja de contestar por donde lo hacía.
    private func networkChanged() {
        networkCheck?.cancel()
        networkCheck = Task {
            try? await Task.sleep(for: networkSettling)
            if !Task.isCancelled { await refresh(devices.filter { $0.type == .starlink }) }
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
        unreachable = []
        isOffline = false
        lastRefresh = nil
        unprovenWatches = [:]
        lastCommands = [:]
        pendingCommands.values.forEach { $0.task?.cancel() }
        pendingCommands = [:]
        vacuumCommands = [:]
        isSmartHomeConnected = services.secrets.read(Self.smartHomeKey) != nil
        smartHomeIssue = nil
        dreameAccount = savedDreameAccount
        vacuumIssue = nil
        starlinkAccount = savedStarlinkAccount
        isStarlinkSessionExpired = false
        networkCheck?.cancel()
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
        services.network.onChange = { [weak self] in self?.networkChanged() }
        syncLocalDevice()
    }

    private func edit(_ id: Device.ID, isSaved: Bool = true, _ change: (inout Device) -> Void) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        var device = devices[index]
        change(&device)
        guard device != devices[index] else { return }
        devices[index] = device
        if isSaved { persist() }
    }

    private func persist() {
        do {
            try services.store.save(devices)
        } catch {
            storageIssue = "No se han podido guardar los cambios: \(error.localizedDescription)"
        }
    }
}
