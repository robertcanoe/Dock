/// Avisa de que el iPhone ha cambiado de red: al llegar a casa, al salir o al apagar el wifi.
@MainActor
protocol NetworkMonitoring: AnyObject {
    var onChange: (() -> Void)? { get set }
}
