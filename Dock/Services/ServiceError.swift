import Foundation

/// Fallos al consultar una fuente externa, con un mensaje listo para mostrar.
enum ServiceError: LocalizedError, Equatable {
    case offline
    case timedOut
    case http(Int)
    case connectionFailed
    case unexpectedFormat
    case unknownModel(String)
    case noSignedFirmware
    case noFirmwareInNotes
    case corosRefused

    init(_ error: URLError) {
        self = switch error.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .networkConnectionLost: .offline
        case .timedOut: .timedOut
        default: .connectionFailed
        }
    }

    var errorDescription: String? {
        switch self {
        case .offline: "No hay conexión a internet."
        case .timedOut: "El servidor ha tardado demasiado en responder."
        case .http(let code): "El servidor ha respondido con un error (\(code))."
        case .connectionFailed: "No se ha podido conectar con el servidor."
        case .unexpectedFormat: "La respuesta del servidor no tiene el formato esperado."
        case .unknownModel(let identifier): "ipsw.me no reconoce el modelo «\(identifier)». Revisa el identificador."
        case .noSignedFirmware: "Apple no firma ahora mismo ninguna versión para este modelo."
        case .noFirmwareInNotes: "No se ha encontrado ninguna versión de firmware en el artículo de COROS."
        case .corosRefused: "La web de COROS no ha permitido la consulta automática. Abre las notas de versión para verla tú."
        }
    }
}
