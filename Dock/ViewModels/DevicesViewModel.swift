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
    private(set) var isDemo: Bool
    /// Fallo al leer o guardar la biblioteca; la vista lo muestra y lo descarta.
    var storageIssue: String?

    @ObservationIgnored private var services: DockServices
    @ObservationIgnored private let makeServices: @MainActor (_ isDemo: Bool) -> DockServices
    @ObservationIgnored private var lastRefresh: Date?

    init(isDemo: Bool, makeServices: @escaping @MainActor (_ isDemo: Bool) -> DockServices) {
        self.isDemo = isDemo
        self.makeServices = makeServices
        services = makeServices(isDemo)
        load()
    }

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
    func save(_ edited: Device) {
        var device = edited.cleanedUp()
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            // Con otro modelo, la última versión que se conocía ya no es la suya.
            if device.modelIdentifier != devices[index].modelIdentifier { device.update = nil }
            devices[index] = device
        } else {
            devices.append(device)
        }
        issues[device.id] = nil
        persist()
    }

    func remove(_ id: Device.ID) {
        devices.removeAll { $0.id == id }
        issues[id] = nil
        persist()
    }

    /// Cambia entre los datos de demostración y la biblioteca real, que se conserva intacta.
    func setDemo(_ isDemo: Bool) async {
        guard isDemo != self.isDemo else { return }
        self.isDemo = isDemo
        services = makeServices(isDemo)
        load()
        await refreshAll()
    }

    // MARK: - Comprobaciones

    /// Al pasar a primer plano: la batería, al momento; lo demás, si ha pasado un rato.
    func becomeActive(now: Date = .now) async {
        syncLocalDevice()
        if let lastRefresh, now.timeIntervalSince(lastRefresh) < 15 * 60 { return }
        await refreshAll()
    }

    func refreshAll() async {
        lastRefresh = .now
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
            await checkAppleUpdate(id)
        case .iPad:
            await checkAppleUpdate(id)
        case .corosWatch, .computer:
            break
        }
    }

    private func checkAppleUpdate(_ id: Device.ID) async {
        guard let identifier = device(id)?.modelIdentifier else { return }
        do {
            let release = try await services.appleUpdates.latestRelease(for: identifier)
            guard let current = device(id) else { return }
            // Si han cambiado el modelo mientras tanto, la respuesta es de otro dispositivo.
            guard current.modelIdentifier == identifier else { return await checkAppleUpdate(id) }
            issues[id] = nil
            edit(id) { device in
                device.modelName = device.modelName ?? release.modelName
                device.update = release.update
            }
        } catch {
            issues[id] = error.localizedDescription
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

    // MARK: - Persistencia

    /// Dispositivos de la primera ejecución: el iPhone se rellena solo y los demás se configuran.
    private static var starterDevices: [Device] {
        [
            Device(type: .iPhone, name: "Mi iPhone"),
            Device(type: .iPad, name: "Mi iPad"),
            Device(type: .corosWatch, name: "COROS Watch")
        ]
    }

    private func load() {
        busy = []
        issues = [:]
        do {
            devices = try services.store.load() ?? Self.starterDevices
        } catch {
            devices = Self.starterDevices
            storageIssue = "No se ha podido leer la biblioteca guardada, así que empiezas con una nueva. "
                + "Hay una copia de la anterior junto a los datos de la app."
        }
        services.local.onBatteryChange = { [weak self] in self?.syncLocalDevice() }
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
