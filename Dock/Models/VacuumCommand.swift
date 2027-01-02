import Foundation

/// Orden para el robot.
enum VacuumCommand: Hashable, Sendable {
    /// Empezar a limpiar toda la casa o seguir por donde iba.
    case start
    /// Limpiar solo unas habitaciones.
    case clean([VacuumRoomTask])
    case pause
    /// Volver a la base.
    case dock
    /// Hacer sonar el robot para encontrarlo.
    case locate

    /// Servicio y acción que le corresponden en el protocolo de los robots (MIoT).
    var action: (service: Int, number: Int) {
        switch self {
        case .start: (2, 1)
        case .clean: (4, 1)
        case .pause: (2, 2)
        case .dock: (3, 1)
        case .locate: (7, 1)
        }
    }

    /// Lo que hay que decirle además, con el número de cada propiedad.
    var inputs: [(property: Int, value: JSONValue)] {
        guard case .clean(let tasks) = self else { return [] }
        // El 18 es limpiar por habitaciones.
        return [(1, .number(18)), (10, .text(JSONValue.object(["selects": .list(tasks.map(\.json))]).json))]
    }
}

/// Cómo limpiar una habitación del mapa.
struct VacuumRoomTask: Hashable, Sendable {
    let room: VacuumMap.Room.ID
    var times = 1
    var suction = 1
    var water = 2
    var order = 1

    fileprivate var json: JSONValue { .list([room, times, suction, water, order].map { .number(Double($0)) }) }
}

extension VacuumMap {
    /// Lo que hay que pedir para limpiar unas habitaciones como se limpian desde Dreamehome: cada una con sus ajustes
    /// o, si no los tiene, con los del robot.
    func tasks(for rooms: [Room.ID], with robot: VacuumState) -> [VacuumRoomTask] {
        rooms.enumerated().compactMap { index, id in
            guard let room = self.rooms.first(where: { $0.id == id }) else { return nil }
            let settings = robot[.usesRoomSettings] == 0 ? nil : room.settings
            return VacuumRoomTask(
                room: id, times: settings?.times ?? 1, suction: settings?.suction ?? robot[.suction] ?? 1,
                water: settings?.water ?? robot[.water] ?? 2,
                // Los robots con ajustes por habitación llevan su propio orden y se lían si se les da otro.
                order: robot[.usesRoomSettings] == nil ? index + 1 : 1
            )
        }
    }
}

extension VacuumState {
    /// Hay una limpieza a medias, aunque esté en pausa.
    var isCleaningUnderway: Bool { activity == .cleaning || activity == .paused }

    /// Si tiene sentido dar una orden ahora mismo.
    func allows(_ command: VacuumCommand) -> Bool {
        guard isOnline else { return false }
        return switch command {
        case .start: activity != .cleaning
        // Con otra a medias, primero hay que terminarla.
        case .clean(let tasks): !tasks.isEmpty && !isCleaningUnderway
        case .pause: [.cleaning, .returning].contains(activity)
        case .dock: ![.docked, .charging, .returning].contains(activity)
        case .locate: true
        }
    }

    /// Cómo queda el robot si hace caso, para enseñarlo mientras la nube lo confirma.
    func applying(_ command: VacuumCommand) -> VacuumState {
        var robot = self
        switch command {
        case .start, .clean:
            if activity != .paused { robot[.cleaningTime] = 0; robot[.cleanedArea] = 0 }
            robot[.state] = 1
        case .pause: robot[.state] = 3
        case .dock: robot[.state] = 5
        case .locate: return self
        }
        // Al volver a intentarlo se da por resuelto lo que lo tenía parado.
        robot[.problem] = 0
        return robot
    }
}
