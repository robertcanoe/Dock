import Foundation

/// Datos ficticios del modo demo: permiten recorrer toda la interfaz en el simulador y en las
/// previews, sin red, sin Bluetooth y sin dispositivos reales.
enum DemoData {
    static func devices(now: Date = .now) -> [Device] {
        [iPhone(now: now), iPad(now: now), watch(now: now), computer(now: now)]
    }

    static func iPhone(now: Date = .now) -> Device {
        Device(
            id: id(1),
            type: .iPhone,
            name: "Mi iPhone",
            modelName: "iPhone 16 Pro",
            modelIdentifier: "iPhone17,1",
            installedVersion: "27.3.1",
            battery: BatteryInfo(level: 80, state: .charging, readAt: now),
            update: UpdateInfo(
                latestVersion: "27.3.1",
                releaseDate: now.addingTimeInterval(-6 * day),
                notesURL: URL(string: "https://support.apple.com/149076"),
                highlights: ["Correcciones de seguridad para tu iPhone."],
                checkedAt: now.addingTimeInterval(-10 * minute)
            )
        )
    }

    static func iPad(now: Date = .now) -> Device {
        Device(
            id: id(2),
            type: .iPad,
            name: "Mi iPad",
            modelName: "iPad mini (A17 Pro)",
            modelIdentifier: "iPad16,1",
            installedVersion: "27.2",
            battery: BatteryInfo(level: 72, readAt: now.addingTimeInterval(-130 * minute)),
            update: UpdateInfo(
                latestVersion: "27.3.1",
                releaseDate: now.addingTimeInterval(-6 * day),
                notesURL: URL(string: "https://support.apple.com/149075"),
                highlights: ["Correcciones de seguridad para tu iPad."],
                checkedAt: now.addingTimeInterval(-10 * minute)
            ),
            batteryFile: BatteryFile(name: BatteryFile.suggestedName, bookmark: Data())
        )
    }

    static func watch(now: Date = .now) -> Device {
        Device(
            id: id(3),
            type: .corosWatch,
            name: "COROS Watch",
            modelName: "COROS PACE 3",
            installedVersion: "3.2108.0",
            // El servicio de batería por Bluetooth da el nivel, pero no si el reloj está cargando.
            battery: BatteryInfo(level: 64, readAt: now.addingTimeInterval(-25 * minute)),
            update: UpdateInfo(
                latestVersion: "3.2208.0",
                releaseDate: now.addingTimeInterval(-20 * day),
                notesURL: CorosModel.pace3.releaseNotesURL,
                highlights: [
                    "Running Efficiency Score: more accurate results on each run.",
                    "Voice Alerts: now available in German and Spanish."
                ],
                checkedAt: now.addingTimeInterval(-10 * minute)
            ),
            coros: CorosConfiguration(
                model: .pace3,
                watch: CorosConfiguration.LinkedWatch(id: watchPeripheral.id, name: watchPeripheral.name)
            )
        )
    }

    /// Lo que encuentra el escáner de Bluetooth en el modo demo.
    static func peripherals(includingAll: Bool) -> [NearbyPeripheral] {
        [watchPeripheral]
            + [NearbyPeripheral(id: id(11), name: "HRM-Dual", signal: -71, hasBatteryService: true)]
            + (includingAll ? [NearbyPeripheral(id: id(12), name: "Altavoz salón", signal: -83)] : [])
    }

    private static let watchPeripheral = NearbyPeripheral(
        id: id(10), name: "COROS PACE 3 7F3A21", signal: -52, isConnectedToPhone: true, hasBatteryService: true
    )

    static func computer(now: Date = .now) -> Device {
        Device(
            id: id(4),
            type: .computer,
            name: "PC Casa",
            modelName: RemoteHost.Kind.linux.title,
            host: RemoteHost(
                kind: .linux,
                tailscaleAddress: "pc-casa.ejemplo.ts.net",
                localAddress: "pc-casa.local",
                username: "ana",
                status: HostStatus(
                    route: .tailscale,
                    latency: 0.014,
                    ports: [22: .open, 5900: .closed],
                    checkedAt: now.addingTimeInterval(-2 * minute)
                )
            )
        )
    }

    /// Lo que encuentra la búsqueda en la red local en el modo demo.
    static let nearbyHosts: [(host: NearbyHost, address: String)] = [
        (NearbyHost(name: "MacBook Pro de Ana", services: [.ssh, .vnc]), "MacBook-Pro-de-Ana.local"),
        (NearbyHost(name: "raspberrypi", services: [.ssh]), "raspberrypi.local")
    ]

    private static let minute: TimeInterval = 60
    private static let day: TimeInterval = 86_400

    /// Identificadores fijos para que las previews y los tests sean reproducibles.
    private static func id(_ index: UInt8) -> UUID {
        UUID(uuid: (0xD0, 0xC, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, index))
    }
}
