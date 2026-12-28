import Foundation

/// Orden para el robot.
enum VacuumCommand: CaseIterable, Sendable {
    /// Empezar a limpiar o seguir por donde iba.
    case start
    case pause
    /// Volver a la base.
    case dock
    /// Hacer sonar el robot para encontrarlo.
    case locate

    /// Servicio y acción que le corresponden en el protocolo de los robots (MIoT).
    var action: (service: Int, number: Int) {
        switch self {
        case .start: (2, 1)
        case .pause: (2, 2)
        case .dock: (3, 1)
        case .locate: (7, 1)
        }
    }
}

extension VacuumState {
    /// Si tiene sentido dar una orden ahora mismo.
    func allows(_ command: VacuumCommand) -> Bool {
        guard isOnline else { return false }
        return switch command {
        case .start: activity != .cleaning
        case .pause: [.cleaning, .returning].contains(activity)
        case .dock: ![.docked, .charging, .returning].contains(activity)
        case .locate: true
        }
    }

    /// Cómo queda el robot si hace caso, para enseñarlo mientras la nube lo confirma.
    func applying(_ command: VacuumCommand) -> VacuumState {
        var robot = self
        switch command {
        case .start:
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
