import Foundation

/// Antena que hay en la cuenta de Starlink.
struct StarlinkListing: Hashable, Sendable {
    let dishID: String
    var routerID: String?
    /// Nombre que le ha puesto el usuario en la web de Starlink.
    var name: String?
}

/// Lo que ha contestado una antena y por dónde.
struct StarlinkReading: Hashable, Sendable {
    let dishID: String
    var routerID: String?
    let route: StarlinkRoute
    var status: StarlinkStatus
}

/// Antenas de Starlink. Dock solo lee: no hay ninguna orden que cambie nada en ellas.
protocol StarlinkServing: Sendable {
    /// Cómo está una antena. Si todavía no se sabe cuál es, contesta la primera que haya.
    func reading(of dish: StarlinkState?, via route: StarlinkRoute) async throws -> StarlinkReading
    func history(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkHistory
    func skyMap(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkSkyMap
    /// Su wifi: los routers que lo dan y lo que hay conectado.
    func wifi(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkWifi

    /// Comprueba que la sesión funciona y la guarda.
    func signIn(with session: StarlinkSession) async throws
    /// Antenas de la cuenta.
    func dishes() async throws -> [StarlinkListing]
    func plan(of dish: StarlinkState) async throws -> StarlinkPlan
}

extension StarlinkServing {
    /// Prueba cada vía, por orden, hasta que la antena conteste por una.
    func reading(of dish: StarlinkState?, trying routes: [StarlinkRoute]) async throws -> StarlinkReading {
        var failure: any Error = StarlinkError.notAtHome
        for route in routes {
            do { return try await reading(of: dish, via: route) } catch { failure = error }
        }
        if routes.count > 1, failure as? StarlinkError == .signedOut { failure = StarlinkError.awayWithoutAccount }
        throw failure
    }
}

/// Fallos al preguntar a Starlink, con un mensaje listo para mostrar.
enum StarlinkError: LocalizedError, Equatable {
    /// Nadie contesta en la dirección de la antena.
    case notAtHome
    case routerNotFound
    case signedOut
    /// No contesta en esta red y tampoco hay cuenta con la que preguntar desde fuera.
    case awayWithoutAccount
    case expiredSession
    /// Starlink ha perdido el contacto con la antena.
    case disconnected(lastSeen: Date?)
    case noDishes
    case refused(code: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .notAtHome:
            "La antena no contesta en esta red. Comprueba que el iPhone está en el wifi de Starlink y que Dock puede "
                + "usar la red local, en Ajustes → Apps → Dock."
        case .routerNotFound:
            "El router no contesta. Solo se puede preguntar a uno de Starlink, y Dock necesita permiso para usar la "
                + "red local: está en Ajustes → Apps → Dock."
        case .signedOut:
            "Falta entrar en tu cuenta de Starlink. Hazlo en Ajustes."
        case .awayWithoutAccount:
            "La antena no contesta en esta red. Para verla desde fuera de casa, entra en tu cuenta de Starlink, en "
                + "Ajustes."
        case .expiredSession:
            "La sesión de Starlink ha caducado. Vuelve a entrar en Ajustes."
        case .disconnected:
            "Starlink no consigue hablar con la antena: está apagada o no le llega la señal."
        case .noDishes:
            "En tu cuenta de Starlink no hay ninguna antena."
        case .refused(let code, let message):
            "Starlink ha rechazado la petición: \(message) (\(code))."
        }
    }
}

/// Lo que Dock pregunta a la antena y al router. El número es el que tiene en su protocolo.
enum StarlinkQuestion: Int, Sendable {
    case status = 1004
    case history = 1007
    case skyMap = 2008
    /// Estas dos se le hacen al router.
    case clients = 3002
    case wifi = 3009

    var isForTheRouter: Bool { self == .clients || self == .wifi }

    /// La pregunta, lista para mandar. Por internet hay que decir a qué aparato va.
    func message(to device: String? = nil) -> [UInt8] {
        (device.map { ProtobufMessage.field(13, $0.utf8) } ?? []) + ProtobufMessage.field(rawValue, [])
    }

    /// Lo que se ha contestado a esta pregunta.
    func answer(in response: HTTPResponse) throws -> ProtobufMessage {
        let message = try GRPCWeb.message(in: response)
        if let result = message.message(2), let code = result.integer(1), code != 0 {
            throw GRPCError(code: code, message: result.text(2) ?? "")
        }
        let field = switch self {
        case .status: 2004
        case .history: 2006
        case .skyMap, .clients, .wifi: rawValue
        }
        guard let answer = message.message(field) else { throw ServiceError.unexpectedFormat }
        return answer
    }
}
