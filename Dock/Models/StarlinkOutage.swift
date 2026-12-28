import Foundation

/// Rato en el que la antena no da internet.
struct StarlinkOutage: Codable, Hashable, Sendable {
    enum Cause: Int, Codable, Sendable {
        case unknown = 0
        case booting = 1
        case stowed = 2
        case overheated = 3
        case noSchedule = 4
        case noSatellites = 5
        case obstructed = 6
        case noSignal = 7
        case noInternet = 8
        case moving = 9
        case cableTest = 10
        case sleeping = 11
        case searching = 13
        case silenced = 14
    }

    let cause: Cause
    let start: Date?
    /// Segundos que ha durado o, si sigue, los que lleva.
    let duration: TimeInterval
}

extension StarlinkOutage {
    /// Los cortes cuentan el tiempo como el GPS: desde el 6 de enero de 1980 y sin los 18 segundos que se han
    /// añadido desde entonces.
    static let gpsEpoch: TimeInterval = 315_964_800 - 18

    /// `startsAt` es el campo del principio, en nanosegundos desde `epoch`; el siguiente es lo que ha durado.
    init(_ message: ProtobufMessage, cause: Cause? = nil, startsAt field: Int, since epoch: TimeInterval) {
        self.cause = cause ?? message.integer(1).flatMap(Cause.init) ?? .unknown
        start = message.integer(field).map { Date(timeIntervalSince1970: Double($0) / 1e9 + epoch) }
        duration = Double(message.integer(field + 1) ?? 0) / 1e9
    }

    /// Corte apuntado en el registro de sucesos, donde las causas llevan otros números. `nil` si no era un corte.
    init?(event: ProtobufMessage) {
        guard let cause = event.integer(2).flatMap({ Self.causes[$0] }) else { return nil }
        self.init(event, cause: cause, startsAt: 3, since: 0)
    }

    private static let causes: [Int: Cause] = [
        1: .unknown, 2: .booting, 3: .stowed, 4: .overheated, 5: .noSchedule, 6: .noSatellites, 7: .obstructed,
        8: .noSignal, 9: .noInternet, 10: .sleeping, 19: .searching, 50: .silenced
    ]
}

extension StarlinkOutage.Cause {
    var title: String {
        switch self {
        case .unknown: "Sin conexión"
        case .booting: "Arrancando"
        case .stowed: "Plegada"
        case .overheated: "Apagada por calor"
        case .noSchedule, .searching: "Buscando satélites"
        case .noSatellites: "Sin satélites"
        case .obstructed: "Tapada"
        case .noSignal: "Sin señal"
        case .noInternet: "Sin internet"
        case .moving: "Recolocándose"
        case .cableTest: "Probando el cable"
        case .sleeping: "En reposo"
        case .silenced: "En pausa"
        }
    }

    /// Qué pasa y, si se puede hacer algo, qué.
    var explanation: String {
        switch self {
        case .unknown: "La antena no da internet y no sabe por qué."
        case .booting: "Se está encendiendo. Tarda unos minutos en conectarse."
        case .stowed: "Está plegada para transportarla. Despliégala desde la app de Starlink."
        case .overheated: "Se ha apagado para enfriarse. Volverá sola."
        case .noSchedule: "Starlink todavía no le ha dado turno. Es normal al encenderla o con la red saturada."
        case .noSatellites: "Ahora mismo no pasa ningún satélite a su alcance."
        case .obstructed: "Algo le tapa el cielo: una rama, un tejado, un poste…"
        case .noSignal: "Mira a un satélite, pero no recibe nada."
        case .noInternet: "Tiene señal, pero los datos no llegan a internet."
        case .moving: "Se está moviendo para apuntar mejor."
        case .cableTest: "Está comprobando su cable."
        case .sleeping: "Está en su horario de reposo."
        case .searching: "Está buscando satélites. Pasa al encenderla o al moverla de sitio."
        case .silenced: "Ha dejado de emitir por seguridad o porque se le ha pedido."
        }
    }
}
