import Foundation

/// Aparato que hay en la cuenta de Smart Life.
struct SmartHomeListing: Hashable, Sendable {
    /// Nombre que tiene en la app de Smart Life.
    let name: String
    let state: SmartHomeState
}

/// Aparatos de casa que se controlan por internet.
protocol SmartHomeServing: Sendable {
    /// Qué aparatos hay en la cuenta, por su identificador, y si están conectados. Es la consulta más ligera.
    func connections() async throws -> [String: Bool]
    /// Aparatos de la cuenta y cómo están. A los conocidos no se les vuelve a pedir qué saben hacer.
    func devices(known: [SmartHomeState]) async throws -> [SmartHomeListing]
    /// Vuelve a leer un aparato.
    func refreshed(_ device: SmartHomeState) async throws -> SmartHomeState
    func send(_ command: SmartHomeCommand, to device: SmartHomeState) async throws
}

/// Fallos de la nube de Tuya, con un mensaje listo para mostrar.
enum SmartHomeError: LocalizedError, Equatable {
    case missingKey
    case malformedKey
    case rejectedKey
    case tooManyRequests
    case deviceNotFound
    case refused(code: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingKey: "Falta la clave de Smart Life. Ponla en Ajustes."
        case .malformedKey: "Esa clave no parece de Tuya: tiene que empezar por «sk-»."
        case .rejectedKey: "Tuya no acepta la clave de Smart Life. Comprueba en Ajustes que está entera o pon otra."
        case .tooManyRequests: "Tuya pide esperar un poco antes de volver a intentarlo."
        case .deviceNotFound: "Este aparato ya no está en tu cuenta de Smart Life."
        case .refused(let code, let message): "Tuya ha rechazado la petición: \(message) (\(code))."
        }
    }
}
