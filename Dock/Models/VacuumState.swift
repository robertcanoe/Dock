import Foundation

/// Robot aspirador de la cuenta de Dreamehome: cuál es y cómo está.
struct VacuumState: Codable, Hashable, Sendable {
    /// Lo que lee Dock, con el servicio y el número que tiene en el protocolo de los robots (MIoT).
    enum Property: String, CaseIterable, Sendable {
        case state = "2.1"
        case problem = "2.2"
        case battery = "3.1"
        case charging = "3.2"
        case status = "4.1"
        /// Minutos de la limpieza en marcha o, si no la hay, de la última.
        case cleaningTime = "4.2"
        /// Metros cuadrados de esa misma limpieza.
        case cleanedArea = "4.3"
        case suction = "4.4"
        case water = "4.5"
        /// Cada habitación se limpia con sus propios ajustes.
        case usesRoomSettings = "4.26"
    }

    /// Identificador en la nube de Dreame.
    let dreameID: String
    /// Modelo interno: `dreame.vacuum.r2492a`.
    let model: String
    /// Parte de la nube que atiende a este robot: sin ella no se le pueden mandar órdenes.
    var route: String
    var isOnline: Bool {
        didSet { if isOnline { lastOnline = .now } }
    }
    /// Último valor de cada propiedad, por su número.
    var values: [String: Int] = [:]
    /// Última vez que Dock lo ha visto conectado.
    var lastOnline: Date?

    subscript(property: Property) -> Int? {
        get { values[property.rawValue] }
        set { values[property.rawValue] = newValue }
    }
}

extension VacuumState {
    /// Qué está haciendo, resumido en lo que se enseña.
    enum Activity: Sendable {
        case docked
        case charging
        case cleaning
        case paused
        case returning
        /// Parado fuera de la base.
        case idle
        case error

        var title: String {
            switch self {
            case .docked: "En base"
            case .charging: "Cargando"
            case .cleaning: "Limpiando"
            case .paused: "Pausado"
            case .returning: "Volviendo"
            case .idle: "En espera"
            case .error: "Error"
            }
        }
    }

    /// Qué significa cada valor de `state`. Lavar o secar la mopa y vaciar el depósito cuentan como estar en
    /// la base.
    private static let states: [Activity: Set<Int>] = [
        .docked: [8, 9, 13, 14, 16, 19, 20, 21, 22, 30, 32, 33, 34, 35, 36, 103, 104, 105, 106, 116, 117],
        .charging: [6, 24, 118],
        .cleaning: [1, 7, 11, 12, 15, 23, 25, 26, 27, 37, 38, 96, 97, 98, 101, 107, 109, 113, 114, 120, 122],
        .paused: [3, 95, 99, 102, 108, 115],
        .returning: [5, 10, 17, 18, 28, 31, 121],
        .error: [4]
    ]

    /// Qué significa cada valor de `status`, por si `state` trae uno que Dock no conoce.
    private static let statuses: [Activity: Set<Int>] = [
        .charging: [6],
        .cleaning: [2, 4, 5, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27],
        .paused: [1],
        .returning: [3],
        .error: [12]
    ]

    var activity: Activity {
        if problem?.isFault == true { return .error }
        func activity(_ property: Property, in meanings: [Activity: Set<Int>]) -> Activity? {
            self[property].flatMap { value in meanings.first { $0.value.contains(value) }?.key }
        }
        let known = activity(.state, in: Self.states) ?? activity(.status, in: Self.statuses)
        if let known, known != .charging { return known }
        // Los robots más antiguos siguen diciendo que cargan cuando ya han terminado.
        return switch self[.charging] {
        case 1: self[.battery] == 100 ? .docked : .charging
        case 3: .docked
        case 5: .returning
        default: known ?? .idle
        }
    }

    /// Batería, con la hora de la última vez que se vio conectado.
    var battery: BatteryInfo? {
        self[.battery].map { level in
            let state: BatteryInfo.ChargeState = switch self[.charging] {
            case 1: level == 100 ? .full : .charging
            case 3: .full
            default: .unplugged
            }
            return BatteryInfo(level: level, state: state, readAt: lastOnline ?? .now)
        }
    }

    /// Lo que pide mirar, si pide algo.
    var problem: VacuumProblem? {
        // Con poca batería es normal que lo diga mientras se está cargando.
        guard let code = self[.problem], code != 20 || self[.charging] != 1 else { return nil }
        return VacuumProblem(code: code)
    }
}
