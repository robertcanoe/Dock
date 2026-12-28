import Foundation

/// Dependencias de la biblioteca: `live` habla con el sistema y la red, `demo` responde con datos
/// ficticios, y los tests aportan las suyas.
@MainActor
struct DockServices {
    var store: any DeviceStoring
    var local: any LocalDeviceProviding
    var appleUpdates: any AppleUpdateChecking
    var corosFirmware: any CorosFirmwareChecking
    var watch: any WatchBluetoothService
    var hosts: any HostChecking
    var localNetwork: any LocalNetworkBrowsing
    var alerts: any UpdateAlerting
    var smartHome: any SmartHomeServing
    var vacuums: any VacuumServing
    var starlink: any StarlinkServing
    var network: any NetworkMonitoring
    var secrets: any SecretStoring
}
