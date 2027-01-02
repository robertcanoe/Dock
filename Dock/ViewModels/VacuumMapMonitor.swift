import Foundation
import Observation

/// El mapa de la ficha de un robot y las habitaciones elegidas. El plano de la casa no se guarda en ningún sitio: se
/// pide cada vez que se abre la ficha.
@MainActor
@Observable
final class VacuumMapMonitor {
    private(set) var map: VacuumMap?
    private(set) var isLoading = false
    /// Por qué no se ha podido leer.
    private(set) var issue: String?
    /// Habitaciones que se van a limpiar, en el orden en que se han tocado.
    private(set) var selection: [VacuumMap.Room.ID] = []
    /// Las que se han mandado limpiar desde aquí, o ninguna si es toda la casa. El robot tarda un poco en contarlo.
    private var requested: Set<VacuumMap.Room.ID>?

    /// Cada cuánto se pide mientras el robot se mueve. Lo prepara él, así que más a menudo lo entretendría.
    static let pace: Duration = .seconds(8)

    /// Pide el mapa y, si el robot se está moviendo, lo repite hasta que se cierra la ficha.
    func follow(_ id: Device.ID, in model: DevicesViewModel) async {
        if model.device(id)?.vacuum?.isCleaningUnderway == false { requested = nil }
        repeat {
            await refresh(id, in: model)
            guard let activity = model.device(id)?.vacuum?.activity, [.cleaning, .returning].contains(activity) else { return }
            try? await Task.sleep(for: Self.pace)
        } while !Task.isCancelled
    }

    func refresh(_ id: Device.ID, in model: DevicesViewModel) async {
        guard !isLoading, let robot = model.device(id)?.vacuum else { return }
        isLoading = true
        defer { isLoading = false }
        // En su propia tarea: al cerrar la ficha, termina en vez de contar como un fallo.
        let result = await Task { await model.vacuumMap(of: robot) }.value
        switch result {
        case .success(let latest):
            map = latest
            issue = nil
            selection.removeAll { id in !latest.rooms.contains { $0.id == id } }
        case .failure(let error):
            // Si ya se veía uno, se queda.
            issue = map == nil ? error.localizedDescription : nil
        }
    }

    #if DEBUG
    init() { selection = Self.launchSelection }

    /// Habitaciones ya elegidas con el argumento `-rooms 3`, que deja al robot del modo demo en su base.
    nonisolated static var launchSelection: [VacuumMap.Room.ID] {
        UserDefaults.standard.string(forKey: "rooms")?.split(separator: ",").compactMap { Int($0) } ?? []
    }
    #endif

    // MARK: - Habitaciones

    func toggle(_ room: VacuumMap.Room.ID) {
        if let index = selection.firstIndex(of: room) { selection.remove(at: index) } else { selection.append(room) }
    }

    /// Manda limpiar las habitaciones elegidas.
    func cleanSelection(with id: Device.ID, in model: DevicesViewModel) {
        guard let map, let robot = model.device(id)?.vacuum,
              model.send(.clean(map.tasks(for: selection, with: robot)), to: id) != nil
        else { return }
        begin(Set(selection))
    }

    /// Manda limpiar toda la casa.
    func cleanAll(with id: Device.ID, in model: DevicesViewModel) {
        if model.send(.start, to: id) != nil { begin([]) }
    }

    /// El recorrido que se ve es el de la limpieza anterior.
    private func begin(_ rooms: Set<VacuumMap.Room.ID>) {
        requested = rooms
        selection = []
        map?.path = []
    }

    /// Las que se están limpiando, o ninguna si es toda la casa.
    var activeRooms: Set<VacuumMap.Room.ID> { requested ?? map?.activeRooms ?? [] }

    /// «Baño» o «Baño y Cocina».
    func names(of rooms: some Sequence<VacuumMap.Room.ID>) -> String {
        rooms.compactMap { id in map?.rooms.first { $0.id == id }?.name }.formatted(.list(type: .and).locale(Locale(identifier: "es")))
    }
}
