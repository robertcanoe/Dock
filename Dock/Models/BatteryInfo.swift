import Foundation

/// Lectura de batería de un dispositivo y el momento en que se tomó.
struct BatteryInfo: Codable, Hashable, Sendable {
    enum ChargeState: String, Codable, Sendable {
        case unknown
        case unplugged
        case charging
        case full

        var title: String? {
            switch self {
            case .unknown: nil
            case .unplugged: "En uso"
            case .charging: "Cargando"
            case .full: "Carga completa"
            }
        }
    }

    /// Umbral a partir del cual se avisa de batería baja, el mismo que usa iOS.
    static let lowLevel = 20

    /// Porcentaje de 0 a 100.
    let level: Int
    let state: ChargeState
    let readAt: Date
    /// El nivel es aproximado: iOS lo ha dado redondeado de 5 en 5.
    let isRounded: Bool

    init(level: Int, state: ChargeState = .unknown, readAt: Date = .now, isRounded: Bool = false) {
        self.level = min(max(level, 0), 100)
        self.state = state
        self.readAt = readAt
        self.isRounded = isRounded
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            level: try values.decode(Int.self, forKey: .level),
            state: try values.decode(ChargeState.self, forKey: .state),
            readAt: try values.decode(Date.self, forKey: .readAt),
            // Las lecturas guardadas por la primera versión no lo tienen.
            isRounded: try values.decodeIfPresent(Bool.self, forKey: .isRounded) ?? false
        )
    }

    /// «27 %», o «≈25 %» si es aproximado.
    var percentage: String { (isRounded ? "≈" : "") + level.formatted(.percent) }

    var isCharging: Bool { state == .charging || state == .full }

    var isLow: Bool { level <= Self.lowLevel && !isCharging }

    /// Una lectura de hace más de una hora se enseña con su antigüedad: el reloj puede llevar un
    /// rato fuera de alcance.
    func isOutdated(now: Date = .now) -> Bool { now.timeIntervalSince(readAt) > 3600 }

    var symbolName: String {
        if isCharging { return "battery.100percent.bolt" }
        return switch level {
        case ..<13: "battery.0percent"
        case ..<38: "battery.25percent"
        case ..<63: "battery.50percent"
        case ..<88: "battery.75percent"
        default: "battery.100percent"
        }
    }
}
