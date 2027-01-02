import Foundation

/// Robot que hay en la cuenta de Dreamehome.
struct VacuumListing: Hashable, Sendable {
    /// Nombre que tiene en la app de Dreamehome.
    let name: String
    /// Nombre comercial: «Dreame L40 Ultra».
    let modelName: String
    var state: VacuumState
}

/// Datos con los que se entra en Dreamehome. La contraseña no se guarda en ningún sitio.
struct DreameCredentials: Sendable {
    var email = ""
    var password = ""
    var region = DreameRegion.eu
}

/// Robots aspiradores que se controlan por internet.
protocol VacuumServing: Sendable {
    /// Inicia sesión. Si va bien, la sesión queda guardada para la próxima vez.
    func signIn(with credentials: DreameCredentials) async throws
    /// Robots de la cuenta y cómo están.
    func robots() async throws -> [VacuumListing]
    func send(_ command: VacuumCommand, to robot: VacuumState) async throws
    /// Mapa de la casa, con el recorrido de la limpieza en marcha o de la última.
    func map(of robot: VacuumState) async throws -> VacuumMap
}

/// Fallos de la nube de Dreame, con un mensaje listo para mostrar.
enum DreameError: LocalizedError, Equatable {
    case signedOut
    /// Con lo que ha contestado Dreame, si ha dicho algo.
    case wrongCredentials(answer: String?)
    case expiredSession
    case tooManyRequests
    case robotNotFound
    /// La nube ha pasado la orden, pero el robot no ha confirmado a tiempo que le ha llegado.
    case unconfirmed
    /// Contesta algo que Dock no entiende: puede que Dreame haya cambiado su nube.
    case unknownAnswer(status: Int)
    case refused(code: Int, message: String)
    case noMap
    /// Con lo que ha fallado: pedirlo, bajarlo o entenderlo.
    case unreadableMap(reason: String)

    var errorDescription: String? {
        switch self {
        case .signedOut:
            "Falta entrar en Dreamehome. Hazlo en Ajustes."
        case .wrongCredentials(let answer):
            "Dreamehome no acepta esos datos. Revisa el email, la contraseña y la región."
                + (answer.map { " Ha contestado: «\($0)»." } ?? "")
        case .expiredSession:
            "La sesión de Dreamehome ha caducado. Vuelve a entrar en Ajustes."
        case .tooManyRequests:
            "Dreamehome pide esperar un poco antes de volver a intentarlo."
        case .robotNotFound:
            "Este robot ya no está en tu cuenta de Dreamehome."
        case .unconfirmed:
            "El robot no ha confirmado la orden. Si no hace caso, prueba otra vez."
        case .unknownAnswer(let status):
            "Dreamehome ha contestado algo que Dock no entiende (\(status)). Puede que Dreame haya cambiado su "
                + "servicio: mira si hay una versión nueva de Dock."
        case .refused(let code, let message):
            "Dreamehome ha rechazado la petición: \(message) (\(code))."
        case .noMap:
            "El robot no tiene ningún mapa guardado. Hazlo en Dreamehome y saldrá aquí."
        case .unreadableMap(let reason):
            "No se ha podido leer el mapa: \(reason)."
        }
    }
}
