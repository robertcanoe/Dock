import Foundation

/// Preferencia del modo demo. Viene activado en el simulador, donde no hay batería ni Bluetooth
/// reales, y desactivado en el iPhone. También se puede forzar con el argumento `-demoMode YES`.
enum DemoMode {
    private static let key = "demoMode"

    static var isEnabled: Bool {
        get {
            let defaults = UserDefaults.standard
            return defaults.object(forKey: key) == nil ? isSimulator : defaults.bool(forKey: key)
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }
}
