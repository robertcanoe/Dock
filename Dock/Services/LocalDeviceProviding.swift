import Foundation

/// Datos que solo puede dar el propio iPhone.
struct LocalDeviceSnapshot: Equatable, Sendable {
    /// Identificador de hardware (`hw.machine`), por ejemplo `iPhone16,1`.
    let modelIdentifier: String
    let systemVersion: String
    /// `nil` si el sistema no la conoce, como ocurre en el simulador.
    let battery: BatteryInfo?
}

@MainActor
protocol LocalDeviceProviding: AnyObject {
    /// Se llama cada vez que cambia el nivel de batería o el estado de carga.
    var onBatteryChange: (() -> Void)? { get set }

    func snapshot() -> LocalDeviceSnapshot
}
