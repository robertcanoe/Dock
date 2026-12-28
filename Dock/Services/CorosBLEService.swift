@preconcurrency import CoreBluetooth
import Observation

/// Busca relojes cercanos y lee la batería de los vinculados con CoreBluetooth.
///
/// Solo usa dos servicios estándar: el de batería (`180F`) y, si el reloj lo tiene, el de información del
/// dispositivo (`180A`), para saber qué firmware lleva. El `CBCentralManager` no se crea hasta que hace
/// falta, porque es lo que hace que iOS pida permiso.
@MainActor
@Observable
final class CorosBLEService: NSObject, WatchBluetoothService {
    private static let batteryService = CBUUID(string: "180F")
    private static let batteryLevel = CBUUID(string: "2A19")
    private static let deviceInformation = CBUUID(string: "180A")
    private static let firmwareRevisions = [CBUUID(string: "2A26"), CBUUID(string: "2A28")]
    private static let heartRate = CBUUID(string: "180D")
    /// Servicios que se leen de un reloj vinculado.
    private static let readServices = [batteryService, deviceInformation]

    private(set) var status: BluetoothStatus = .idle
    private(set) var isScanning = false
    private(set) var nearby: [NearbyPeripheral] = []
    private var connections: [UUID: WatchConnection] = [:]

    @ObservationIgnored var onBatteryLevel: ((UUID, Int) -> Void)?
    @ObservationIgnored var onFirmwareVersion: ((UUID, String) -> Void)?
    @ObservationIgnored private var central: CBCentralManager?
    /// CoreBluetooth no retiene los periféricos: hay que guardarlos mientras se usan.
    @ObservationIgnored private var peripherals: [UUID: CBPeripheral] = [:]
    /// Relojes con los que se quiere mantener la conexión.
    @ObservationIgnored private var wanted: Set<UUID> = []
    /// Búsqueda pedida antes de que el Bluetooth estuviera listo.
    @ObservationIgnored private var pendingScanIncludesAll: Bool?
    @ObservationIgnored private var scanTimeout: Task<Void, Never>?

    var wouldAskForPermission: Bool { CBCentralManager.authorization == .notDetermined }

    func connection(to id: UUID) -> WatchConnection {
        connections[id] ?? .disconnected
    }

    // MARK: - Búsqueda

    func startScan(includingAll: Bool) {
        stopScan()
        nearby = []
        guard let central = readyCentral() else {
            pendingScanIncludesAll = includingAll
            return
        }

        // Un reloj conectado al iPhone por la app de COROS deja de anunciarse: no saldría en la
        // búsqueda y hay que pedírselo al sistema.
        let withBattery = Set(central.retrieveConnectedPeripherals(withServices: [Self.batteryService]).map(\.identifier))
        let services = [Self.batteryService, Self.deviceInformation, Self.heartRate]
        for peripheral in central.retrieveConnectedPeripherals(withServices: services) {
            guard let name = peripheral.name else { continue }
            peripherals[peripheral.identifier] = peripheral
            nearby.merge(NearbyPeripheral(
                id: peripheral.identifier,
                name: name,
                isConnectedToPhone: true,
                hasBatteryService: withBattery.contains(peripheral.identifier)
            ))
        }

        central.scanForPeripherals(withServices: includingAll ? nil : [Self.batteryService])
        isScanning = true
        scanTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled else { return }
            self?.stopScan()
        }
    }

    func stopScan() {
        pendingScanIncludesAll = nil
        scanTimeout?.cancel()
        scanTimeout = nil
        if isScanning, status == .ready { central?.stopScan() }
        isScanning = false
    }

    // MARK: - Conexión

    func connect(to id: UUID) {
        wanted.insert(id)
        // Un reloj fuera de alcance ya tiene una petición abierta: lo sigue estando hasta que conteste.
        if connections[id] != .connected, connections[id] != .outOfRange { connections[id] = .connecting }
        // Si el Bluetooth aún no está listo, `centralManagerDidUpdateState` retoma la conexión.
        guard let central = readyCentral() else { return }

        guard let peripheral = peripherals[id] ?? central.retrievePeripherals(withIdentifiers: [id]).first else {
            connections[id] = .failed("iOS ya no recuerda este reloj. Vuelve a vincularlo desde Nearby.")
            return
        }
        peripherals[id] = peripheral
        peripheral.delegate = self

        if peripheral.state == .connected {
            peripheral.discoverServices(Self.readServices)
            return
        }
        central.connect(peripheral)
        // CoreBluetooth no caduca las conexiones. Si está cerca contesta en un par de segundos; pasados seis
        // se da por ausente, pero la petición sigue abierta para conectar en cuanto vuelva.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard let self, connections[id] == .connecting else { return }
            connections[id] = .outOfRange
        }
    }

    func reconnect(to id: UUID) {
        connections[id] = nil
        connect(to: id)
    }

    func disconnect(from id: UUID) {
        wanted.remove(id)
        connections[id] = nil
        guard let peripheral = peripherals.removeValue(forKey: id), status == .ready else { return }
        central?.cancelPeripheralConnection(peripheral)
    }

    /// El gestor, solo si ya se puede usar. La primera vez lo crea.
    private func readyCentral() -> CBCentralManager? {
        if central == nil {
            status = .starting
            central = CBCentralManager(
                delegate: self,
                queue: .main,
                options: [CBCentralManagerOptionShowPowerAlertKey: false]
            )
        }
        return status == .ready ? central : nil
    }
}

// MARK: - CBCentralManagerDelegate

// El gestor entrega sus avisos en la cola principal, así que la conformidad puede quedarse en el
// actor principal; `@preconcurrency` lo comprueba en ejecución.
extension CorosBLEService: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        status = switch central.state {
        case .poweredOn: .ready
        case .poweredOff: .poweredOff
        case .unauthorized: .unauthorized
        case .unsupported: .unsupported
        case .unknown, .resetting: .starting
        @unknown default: .starting
        }

        guard status == .ready else {
            // Al apagarse el Bluetooth, los periféricos conocidos dejan de ser válidos.
            isScanning = false
            peripherals = [:]
            for id in wanted { connections[id] = .disconnected }
            return
        }
        if let includingAll = pendingScanIncludesAll { startScan(includingAll: includingAll) }
        for id in wanted { connect(to: id) }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let hasBattery = services.contains(Self.batteryService)
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        // Sin nombre no hay forma de reconocerlo, salvo que al menos publique su batería.
        guard let name = name ?? (hasBattery ? "Sin nombre" : nil) else { return }

        peripherals[peripheral.identifier] = peripheral
        // 127 significa que no se ha podido medir la señal.
        let signal = RSSI.intValue == 127 ? nil : RSSI.intValue
        nearby.merge(NearbyPeripheral(
            id: peripheral.identifier, name: name, signal: signal, hasBatteryService: hasBattery
        ))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        peripheral.discoverServices(Self.readServices)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        fail(peripheral, error?.localizedDescription ?? "No se ha podido conectar con el reloj.")
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        guard wanted.contains(peripheral.identifier) else { return }
        // Se ha alejado: se deja una petición abierta para reconectar cuando vuelva.
        if case .failed = connection(to: peripheral.identifier) { return }
        connections[peripheral.identifier] = .outOfRange
        central.connect(peripheral)
    }

    private func fail(_ peripheral: CBPeripheral, _ message: String) {
        connections[peripheral.identifier] = .failed(message)
        central?.cancelPeripheralConnection(peripheral)
    }
}

// MARK: - CBPeripheralDelegate

extension CorosBLEService: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.batteryService }) else {
            fail(peripheral, error?.localizedDescription ?? "Este dispositivo no publica su batería por Bluetooth.")
            return
        }
        peripheral.discoverCharacteristics([Self.batteryLevel], for: service)
        // El firmware es un extra: si el reloj no lo publica, se indica en su ficha.
        if let information = peripheral.services?.first(where: { $0.uuid == Self.deviceInformation }) {
            peripheral.discoverCharacteristics(Self.firmwareRevisions, for: information)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        guard service.uuid == Self.batteryService else {
            for characteristic in service.characteristics ?? [] { peripheral.readValue(for: characteristic) }
            return
        }
        guard let level = service.characteristics?.first(where: { $0.uuid == Self.batteryLevel }) else {
            fail(peripheral, error?.localizedDescription ?? "Este dispositivo no publica su batería por Bluetooth.")
            return
        }
        if level.properties.contains(.notify) { peripheral.setNotifyValue(true, for: level) }
        peripheral.readValue(for: level)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        if Self.firmwareRevisions.contains(characteristic.uuid),
           let version = FirmwareRevisionCharacteristic.version(from: characteristic.value) {
            onFirmwareVersion?(peripheral.identifier, version)
        }
        guard characteristic.uuid == Self.batteryLevel else { return }
        guard let level = BatteryLevelCharacteristic.level(from: characteristic.value) else {
            if let error { fail(peripheral, error.localizedDescription) }
            return
        }
        connections[peripheral.identifier] = .connected
        onBatteryLevel?(peripheral.identifier, level)
    }

    func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
        peripheral.discoverServices(Self.readServices)
    }
}
