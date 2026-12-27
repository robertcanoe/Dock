import Darwin
import Foundation

/// Nivel exacto de la batería del iPhone.
///
/// Desde iOS 17, `UIDevice` se lo da a las apps redondeado de 5 en 5. El sistema también lo publica sin
/// redondear en una notificación interna que Apple no documenta. Por eso solo se acepta si cuadra con el
/// de `UIDevice`: si algún día deja de estar o cambia de formato, se usa el redondeado.
@MainActor
final class SystemBatteryLevel {
    private static let notification = "com.apple.system.powersources.percent"

    private var token: Int32 = -1

    /// `onChange` se llama con cada 1 %, no cada 5 % como los avisos de `UIDevice`.
    init(onChange: @escaping @MainActor () -> Void) {
        notify_register_dispatch(Self.notification, &token, .main) { _ in
            MainActor.assumeIsolated { onChange() }
        }
    }

    deinit { notify_cancel(token) }

    func level(near rounded: Int) -> Int? {
        var state: UInt64 = 0
        guard notify_get_state(token, &state) == UInt32(NOTIFY_STATUS_OK) else { return nil }
        return Self.level(state: state, near: rounded)
    }

    /// Los ocho bits bajos del estado son el porcentaje. Se admite un margen algo mayor que el del
    /// redondeo, porque `UIDevice` puede ir un paso por detrás.
    nonisolated static func level(state: UInt64, near rounded: Int) -> Int? {
        let level = Int(state & 0xFF)
        return level <= 100 && abs(level - rounded) <= 4 ? level : nil
    }
}
