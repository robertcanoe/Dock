import UIKit

/// Lee la batería, la versión de iOS y el modelo exacto del iPhone en el que corre la app.
@MainActor
final class LocalDeviceService: NSObject, LocalDeviceProviding {
    var onBatteryChange: (() -> Void)?

    private let device = UIDevice.current
    private lazy var systemLevel = SystemBatteryLevel { [weak self] in self?.onBatteryChange?() }

    override init() {
        super.init()
        device.isBatteryMonitoringEnabled = true
        for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(batteryDidChange), name: name, object: nil)
        }
    }

    func snapshot() -> LocalDeviceSnapshot {
        LocalDeviceSnapshot(
            modelIdentifier: Self.modelIdentifier(),
            systemVersion: device.systemVersion,
            battery: battery
        )
    }

    private var battery: BatteryInfo? {
        // El sistema devuelve -1 mientras no conoce el nivel.
        guard device.batteryLevel >= 0 else { return nil }
        let state: BatteryInfo.ChargeState = switch device.batteryState {
        case .charging: .charging
        case .full: .full
        case .unplugged: .unplugged
        default: .unknown
        }
        let rounded = Int((device.batteryLevel * 100).rounded())
        let exact = systemLevel.level(near: rounded)
        // Con la carga completa no hay nada que redondear.
        return BatteryInfo(level: exact ?? rounded, state: state, isRounded: exact == nil && state != .full)
    }

    @objc private func batteryDidChange() {
        onBatteryChange?()
    }

    /// `utsname.machine`, o el modelo simulado cuando se ejecuta en el simulador.
    static func modelIdentifier(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> String {
        if let simulated = environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
