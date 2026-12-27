import Foundation

extension DockServices {
    static func live() -> DockServices {
        let http = URLSessionHTTPClient()
        return DockServices(
            store: FileDeviceStore(url: .applicationSupportDirectory.appending(path: "Dock/devices.json")),
            local: LocalDeviceService(),
            appleUpdates: AppleUpdateService(http: http),
            corosFirmware: CorosFirmwareService(http: http),
            batteryFiles: BatteryFileService(),
            watch: CorosBLEService(),
            hosts: NetworkCheckService(prober: NWPortProber()),
            localNetwork: BonjourBrowser(),
            alerts: UpdateAlertService()
        )
    }

    static func make(isDemo: Bool) -> DockServices {
        isDemo ? .demo() : .live()
    }
}
