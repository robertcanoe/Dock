import Foundation

/// Situación del Bluetooth del iPhone.
enum BluetoothStatus: Equatable, Sendable {
    /// Todavía no se ha usado, así que iOS aún no ha pedido permiso.
    case idle
    case starting
    case ready
    case poweredOff
    case unauthorized
    case unsupported
}

/// Conexión con un reloj vinculado.
enum WatchConnection: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    /// No responde; la petición sigue abierta y se conectará en cuanto se acerque.
    case outOfRange
    case failed(String)
}

/// Periférico Bluetooth que el escáner tiene a la vista.
struct NearbyPeripheral: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    /// Intensidad de la señal en dBm; `nil` si se conoce porque ya está conectado al iPhone.
    var signal: Int?
    var isConnectedToPhone = false
    var hasBatteryService = false

    /// Modelo COROS deducido del nombre que anuncia, por ejemplo «COROS PACE 3 1A2B3C».
    var corosModel: CorosModel? {
        CorosModel.allCases
            .filter { name.localizedCaseInsensitiveContains($0.title) }
            // «VERTIX 2S» también contiene «VERTIX 2»: gana el nombre más largo.
            .max { $0.title.count < $1.title.count }
    }

    var isCoros: Bool { corosModel != nil || name.localizedCaseInsensitiveContains("coros") }
}

extension [NearbyPeripheral] {
    /// Añade o actualiza un periférico y deja primero los COROS, luego los que ya están conectados
    /// al iPhone y después los de mejor señal.
    mutating func merge(_ found: NearbyPeripheral) {
        if let index = firstIndex(where: { $0.id == found.id }) {
            self[index].name = found.name
            self[index].signal = found.signal ?? self[index].signal
            self[index].isConnectedToPhone = self[index].isConnectedToPhone || found.isConnectedToPhone
            self[index].hasBatteryService = self[index].hasBatteryService || found.hasBatteryService
        } else {
            append(found)
        }
        // Muchos auriculares emiten dos señales con el mismo nombre, una de ellas «LE-…» (*Low Energy*).
        let names = Set(map(\.name))
        removeAll { signal in
            guard let match = signal.name.firstMatch(of: /^LE[-_](.+)/) else { return false }
            return !signal.hasBatteryService && names.contains(String(match.output.1))
        }
        sort { lhs, rhs in
            if lhs.isCoros != rhs.isCoros { return lhs.isCoros }
            if lhs.isConnectedToPhone != rhs.isConnectedToPhone { return lhs.isConnectedToPhone }
            let signals = (lhs.signal ?? .min, rhs.signal ?? .min)
            return signals.0 == signals.1 ? lhs.name < rhs.name : signals.0 > signals.1
        }
    }
}

/// Acceso por Bluetooth a los relojes.
@MainActor
protocol WatchBluetoothService: AnyObject {
    var status: BluetoothStatus { get }
    /// Verdadero si usar el Bluetooth ahora haría que iOS pidiera permiso.
    var wouldAskForPermission: Bool { get }
    var isScanning: Bool { get }
    var nearby: [NearbyPeripheral] { get }
    /// Recibe cada lectura de batería: periférico y porcentaje.
    var onBatteryLevel: ((UUID, Int) -> Void)? { get set }
    /// Recibe el firmware que dice llevar un reloj, si lo publica: periférico y versión.
    var onFirmwareVersion: ((UUID, String) -> Void)? { get set }

    func connection(to id: UUID) -> WatchConnection

    /// Busca periféricos que anuncien el servicio de batería, o todos si se pide.
    func startScan(includingAll: Bool)
    func stopScan()

    /// Conecta con un reloj conocido y se suscribe a su batería.
    func connect(to id: UUID)
    /// Lo mismo, pero porque lo pide el usuario: aunque se supiera que no está, se ve cómo lo intenta.
    func reconnect(to id: UUID)
    func disconnect(from id: UUID)
}

/// Característica estándar *Battery Level* (`2A19`): un `UInt8` de 0 a 100.
enum BatteryLevelCharacteristic {
    static func level(from data: Data?) -> Int? {
        guard let byte = data?.first, byte <= 100 else { return nil }
        return Int(byte)
    }
}

/// Características estándar *Firmware Revision* (`2A26`) y *Software Revision* (`2A28`): un texto libre.
enum FirmwareRevisionCharacteristic {
    /// Versión con el formato de COROS, como «3.2208.0». Las demás se descartan: pueden ser la del chip
    /// de Bluetooth o la de otra parte del reloj.
    static func version(from data: Data?) -> String? {
        guard let data, let match = String(decoding: data, as: UTF8.self).firstMatch(of: /(?:^|[^\d.])(\d+\.\d{4}\.\d+)/)
        else { return nil }
        return String(match.output.1)
    }
}
