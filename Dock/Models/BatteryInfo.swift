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

    init(level: Int, state: ChargeState = .unknown, readAt: Date = .now) {
        self.level = min(max(level, 0), 100)
        self.state = state
        self.readAt = readAt
    }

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
