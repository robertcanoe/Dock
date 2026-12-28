import Foundation

extension DockServices {
    static func live() -> DockServices {
        let http = URLSessionHTTPClient()
        let secrets = KeychainService()
        return DockServices(
            store: FileDeviceStore(url: .applicationSupportDirectory.appending(path: "Dock/devices.json")),
            local: LocalDeviceService(),
            appleUpdates: AppleUpdateService(http: http),
            corosFirmware: CorosFirmwareService(http: http),
            watch: CorosBLEService(),
            hosts: NetworkCheckService(prober: NWPortProber()),
            localNetwork: BonjourBrowser(),
            alerts: UpdateAlertService(),
            smartHome: TuyaCloudService(http: http) { secrets.read(DevicesViewModel.smartHomeKey) },
            vacuums: DreameCloudService(http: http, secrets: secrets),
            starlink: StarlinkService(http: http, secrets: secrets),
            network: NetworkMonitor(),
            secrets: secrets
        )
    }

    static func make(isDemo: Bool) -> DockServices {
        isDemo ? .demo() : .live()
    }
}
