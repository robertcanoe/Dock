import Foundation

extension DockServices {
    static func live() -> DockServices {
        let http = URLSessionHTTPClient()
        return DockServices(
            store: FileDeviceStore(url: .applicationSupportDirectory.appending(path: "Dock/devices.json")),
            local: LocalDeviceService(),
            appleUpdates: AppleUpdateService(http: http)
        )
    }

    static func make(isDemo: Bool) -> DockServices {
        isDemo ? .demo() : .live()
    }
}
