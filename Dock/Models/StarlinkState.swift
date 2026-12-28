import Foundation

/// Por dónde quiere el usuario que Dock pregunte a la antena.
enum StarlinkAccess: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Primero en casa y, si no contesta, desde fuera.
    case automatic
    case local
    case remote

    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: "Automático"
        case .local: "Local"
        case .remote: "Externo"
        }
    }

    /// Vías que se prueban, por orden.
    var routes: [StarlinkRoute] {
        switch self {
        case .automatic: [.local, .remote]
        case .local: [.local]
        case .remote: [.remote]
        }
    }
}

/// Vía por la que se llega a la antena.
enum StarlinkRoute: String, Codable, Sendable {
    /// Directamente, por la red de casa.
    case local
    /// Por internet, con la cuenta de Starlink.
    case remote

    var title: String {
        switch self {
        case .local: "Local"
        case .remote: "Externo"
        }
    }
}

/// Antena de Starlink de la biblioteca: cuál es, cómo se llega a ella y cómo está.
struct StarlinkState: Codable, Hashable, Sendable {
    /// Con el que la reconoce Starlink: `ut01234567-…`.
    let dishID: String
    /// Router que sale a internet por ella. Es el que sabe qué hay conectado al wifi.
    var routerID: String?
    var access = StarlinkAccess.automatic
    /// Por dónde ha contestado la última vez.
    var route: StarlinkRoute?
    var status = StarlinkStatus()
    /// Starlink ha perdido el contacto con ella: está apagada o no le llega la señal.
    var isLost = false
    /// Última vez que se ha sabido algo de ella.
    var lastSeen: Date?
    /// Tiene más de un router dando wifi.
    var hasMesh: Bool?

    /// Da internet ahora mismo.
    var isOnline: Bool { !isLost && status.outage == nil && status.suspension == nil }

    var model: StarlinkModel { StarlinkModel(hardware: status.hardware) }

    mutating func update(with reading: StarlinkReading, at date: Date = .now) {
        let hardware = status.hardware
        status = reading.status
        // Desde fuera, a veces solo se sabe lo más básico.
        status.hardware = status.hardware ?? hardware
        routerID = reading.routerID ?? routerID
        route = reading.route
        isLost = false
        lastSeen = date
    }

    /// Starlink contesta, pero dice que no encuentra la antena.
    mutating func lose(lastSeen date: Date?) {
        isLost = true
        route = .remote
        lastSeen = date ?? lastSeen ?? .now
    }
}

/// Modelo de la antena, según el código que da ella misma.
enum StarlinkModel: Sendable {
    case standard
    case mini
    /// Las primeras, sobre un mástil: la redonda y la rectangular con motor.
    case motorized
    case performance
    case unknown

    init(hardware: String?) {
        let code = hardware?.lowercased() ?? ""
        self = if code.contains("mini") {
            .mini
        // Antes que las demás: una de alto rendimiento puede llamarse `rev4_hp_prod1`.
        } else if code.contains("hp") {
            .performance
        } else if code.contains("rev4") || code.contains("rev5") {
            .standard
        } else if code.contains("rev1") || code.contains("rev2") || code.contains("rev3") {
            .motorized
        } else {
            .unknown
        }
    }

    var title: String {
        switch self {
        case .standard: "Starlink Estándar"
        case .mini: "Starlink Mini"
        case .motorized: "Starlink con motor"
        case .performance: "Starlink Alto Rendimiento"
        case .unknown: "Antena de Starlink"
        }
    }
}
