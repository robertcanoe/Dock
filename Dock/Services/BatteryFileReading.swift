import Foundation

/// Lee la batería que el iPad apunta en un archivo.
protocol BatteryFileReading: Sendable {
    func battery(in file: BatteryFile) async throws -> BatteryInfo
}

enum BatteryFileError: LocalizedError, Equatable {
    case unreadable
    case noLevel

    var errorDescription: String? {
        switch self {
        case .unreadable: "No se ha podido leer el archivo. Comprueba que sigue en iCloud Drive o vuelve a elegirlo."
        case .noLevel: "El archivo no contiene ningún porcentaje de batería. Revisa el atajo del iPad."
        }
    }
}
