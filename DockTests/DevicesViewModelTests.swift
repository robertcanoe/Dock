import Foundation
import Testing
@testable import Dock

@MainActor
struct DevicesViewModelTests {
    // MARK: Consulta

    @Test func pendingUpdatesOnlyIncludesOutdatedDevices() {
        let model = DevicesViewModel(isDemo: true) { _ in .demo() }
        #expect(model.pendingUpdates.map(\.type) == [.iPad, .corosWatch])
    }

    @Test(arguments: [
        ("", 9),
        ("mi ip", 2),
        ("PACE", 1),
        ("ordenador", 1),
        ("iPad16,1", 1),
        ("aire", 1),
        ("aspirador", 1),
        ("starlink", 1),
        ("nevera", 0)
    ])
    func searchMatchesNameModelAndType(query: String, count: Int) {
        let model = DevicesViewModel(isDemo: true) { _ in .demo() }
        #expect(model.devices(matching: query).count == count)
    }

    // MARK: iPhone

    @Test func firstLaunchFillsInTheLocalIPhone() throws {
        let store = MemoryDeviceStore()
        let model = DevicesViewModel(services: .stub(store: store))

        #expect(model.devices.map(\.type) == [.iPhone, .iPad, .corosWatch])
        let iPhone = try #require(model.devices.first)
        #expect(iPhone.modelIdentifier == "iPhone16,1")
        #expect(iPhone.installedVersion == "27.2")
        #expect(iPhone.battery?.level == 55)
        #expect(store.load() == model.devices)
    }

    @Test func batteryChangesReachTheLibrary() {
        let local = StubLocalDevice()
        let model = DevicesViewModel(services: .stub(local: local))

        local.current = LocalDeviceSnapshot(
            modelIdentifier: "iPhone16,1",
            systemVersion: "27.2",
            battery: BatteryInfo(level: 56, state: .charging)
        )
        local.onBatteryChange?()
        #expect(model.devices.first?.battery?.level == 56)
        #expect(model.devices.first?.battery?.state == .charging)
    }

    @Test func movingToAnotherIPhoneForgetsTheOldModel() {
        let old = Device(
            type: .iPhone, name: "Mi iPhone", modelName: "iPhone 12", modelIdentifier: "iPhone13,2",
            installedVersion: "27.0", update: UpdateInfo(latestVersion: "27.0")
        )
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([old])))
        #expect(model.devices.first?.modelIdentifier == "iPhone16,1")
        #expect(model.devices.first?.modelName == nil)
        #expect(model.devices.first?.update == nil)
    }

    // MARK: Actualizaciones de Apple

    @Test func refreshDetectsUpdatesForIPhoneAndIPad() async throws {
        let iPad = Device(type: .iPad, name: "Mi iPad", modelIdentifier: "iPad14,5", installedVersion: "27.3.1")
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([Device(type: .iPhone, name: "Mi iPhone"), iPad]),
            appleUpdates: StubAppleUpdates(versions: ["iPhone16,1": "27.3.1", "iPad14,5": "27.3.1"])
        ))
        await model.refreshAll()

        #expect(model.devices[0].updateStatus == .available("27.3.1"))
        #expect(model.devices[0].modelName == "Modelo iPhone16,1")
        #expect(model.devices[1].updateStatus == .upToDate)
        #expect(!model.isRefreshing)
    }

    @Test func failedCheckKeepsTheLastKnownUpdate() async throws {
        var iPad = Device(type: .iPad, name: "Mi iPad", modelIdentifier: "iPad14,5", installedVersion: "27.2")
        iPad.update = UpdateInfo(latestVersion: "27.3")
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([iPad])))
        await model.refresh(iPad.id)

        #expect(model.issues[iPad.id] == ServiceError.unknownModel("iPad14,5").localizedDescription)
        #expect(model.device(iPad.id)?.updateStatus == .available("27.3"))
    }

    @Test func beingOfflineIsAnnouncedAndRetriedOnTheNextLaunch() async {
        let http = StubHTTPClient(.failure(.offline))
        let iPad = Device(type: .iPad, name: "iPad", modelIdentifier: "iPad14,5", installedVersion: "27.2")
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([iPad]), appleUpdates: AppleUpdateService(http: http)
        ))
        await model.becomeActive()
        #expect(model.isOffline)
        #expect(model.issues[iPad.id] == ServiceError.offline.localizedDescription)

        await model.becomeActive()
        #expect(http.requestedURLs.count == 2)
    }

    // MARK: Avisos

    @Test func backgroundCheckAnnouncesANewVersionOnce() async {
        var iPhone = Device(type: .iPhone, name: "Mi iPhone", modelIdentifier: "iPhone16,1", installedVersion: "27.2")
        iPhone.update = UpdateInfo(latestVersion: "27.2")
        let watch = Device(type: .corosWatch, name: "COROS PACE 3", coros: CorosConfiguration(
            model: .pace3, watch: CorosConfiguration.LinkedWatch(id: UUID(), name: "COROS PACE 3 7F3A21")
        ))
        let bluetooth = StubWatchService()
        let alerts = StubAlerts()
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([iPhone, watch]),
            appleUpdates: StubAppleUpdates(versions: ["iPhone16,1": "27.3.1"]),
            watch: bluetooth,
            alerts: alerts
        ))
        await model.checkForUpdatesInBackground()
        await model.checkForUpdatesInBackground()

        #expect(alerts.sent.map(\.title) == ["iOS 27.3.1 disponible"])
        #expect(alerts.scheduledChecks == 2)
        // Con la app cerrada no se toca el Bluetooth.
        #expect(bluetooth.connected.isEmpty)
    }

    // MARK: Ordenadores

    @Test func refreshRecordsWhetherTheComputerIsOnline() async {
        let pc = Device(type: .computer, name: "PC", host: RemoteHost(localAddress: "pc.local"))
        let online = HostStatus(route: .local, latency: 0.002, ports: [22: .open])
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([pc]), hosts: StubHostChecker(status: online)
        ))
        await model.refresh(pc.id)
        #expect(model.device(pc.id)?.host?.status == online)
        #expect(model.issues.isEmpty)
    }

    /// El punto pasa a verde o a rojo, pero no desaparece.
    @Test(arguments: [(HostStatus(route: .local), DeviceConnection.online), (HostStatus(), .offline)])
    func aComputerAlwaysHasADotOnceItHasAnAddress(status: HostStatus, dot: DeviceConnection) async {
        let pc = Device(type: .computer, name: "PC", host: RemoteHost(localAddress: "pc.local"))
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([pc]), hosts: StubHostChecker(status: status)
        ))
        #expect(model.connection(of: pc) == .connecting)
        await model.refresh(pc.id)
        #expect(model.connection(of: model.devices[0]) == dot)
    }

    @Test func onlyDevicesWithoutAConnectionToCheckHaveNoDot() {
        let model = DevicesViewModel(services: .stub())
        #expect(model.connection(of: Device(type: .iPhone, name: "iPhone")) == .online)
        #expect(model.connection(of: Device(type: .iPad, name: "iPad")) == nil)
        #expect(model.connection(of: .draft(.corosWatch)) == nil)
        #expect(model.connection(of: .draft(.computer)) == nil)
    }

    @Test func missingLocalNetworkPermissionIsExplained() async {
        let pc = Device(type: .computer, name: "PC", host: RemoteHost(localAddress: "pc.local"))
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([pc]), hosts: StubHostChecker(status: HostStatus(isLocalNetworkDenied: true))
        ))
        await model.refresh(pc.id)
        #expect(model.issues[pc.id]?.contains("red local") == true)
    }

    @Test func changingTheAddressForgetsTheLastStatus() {
        var pc = Device(type: .computer, name: "PC", host: RemoteHost(localAddress: "pc.local"))
        pc.host?.status = HostStatus(route: .local)
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([pc])))

        pc.host?.username = "ana"
        model.save(pc)
        #expect(model.device(pc.id)?.host?.status != nil)

        pc.host?.localAddress = "otro.local"
        model.save(pc)
        #expect(model.device(pc.id)?.host?.status == nil)
    }

    @Test func returningToTheAppAlwaysChecksComputersButNotUpdates() async {
        let http = StubHTTPClient(.failure(.http(500)))
        let pc = Device(type: .computer, name: "PC", host: RemoteHost(localAddress: "pc.local"))
        let iPad = Device(type: .iPad, name: "iPad", modelIdentifier: "iPad14,5", installedVersion: "27.2")
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([pc, iPad]),
            appleUpdates: AppleUpdateService(http: http),
            hosts: StubHostChecker(status: HostStatus(route: .local))
        ))
        await model.becomeActive()
        #expect(http.requestedURLs.count == 1)

        await model.becomeActive(now: .now.addingTimeInterval(60))
        #expect(http.requestedURLs.count == 1)
        #expect(model.device(pc.id)?.host?.status?.isOnline == true)

        await model.becomeActive(now: .now.addingTimeInterval(3600))
        #expect(http.requestedURLs.count == 2)
    }

    // MARK: Edición

    @Test func changingTheModelDiscardsItsKnownUpdate() {
        var iPad = Device(type: .iPad, name: "Mi iPad", modelIdentifier: "iPad14,5", installedVersion: "27.2")
        iPad.update = UpdateInfo(latestVersion: "27.3")
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([iPad])))

        iPad.name = "iPad del salón"
        model.save(iPad)
        #expect(model.device(iPad.id)?.update != nil)

        iPad.modelIdentifier = "iPad16,3"
        model.save(iPad)
        #expect(model.device(iPad.id)?.update == nil)
    }

    @Test func savingTheFormKeepsReadingsTakenMeanwhile() async throws {
        let iPad = Device(type: .iPad, name: "Mi iPad", modelIdentifier: "iPad14,5", installedVersion: "27.2")
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([iPad]), appleUpdates: StubAppleUpdates(versions: ["iPad14,5": "27.3.1"])
        ))
        var draft = iPad
        await model.refresh(iPad.id)

        draft.name = "iPad del salón"
        model.save(draft)
        #expect(model.device(iPad.id)?.name == "iPad del salón")
        #expect(model.device(iPad.id)?.updateStatus == .available("27.3.1"))
    }

    @Test func changingTheModelDuringACheckRestartsIt() async {
        let iPad = Device(type: .iPad, name: "Mi iPad", modelIdentifier: "iPad99,9", installedVersion: "27.2")
        let store = MemoryDeviceStore([iPad])
        var model: DevicesViewModel?
        let corrected = { @MainActor in
            var iPad = iPad
            iPad.modelIdentifier = "iPad14,5"
            model?.save(iPad)
        }
        model = DevicesViewModel(services: .stub(store: store, appleUpdates: StubAppleUpdates(
            versions: ["iPad14,5": "27.3.1"],
            beforeAnswering: { identifier in if identifier == "iPad99,9" { await corrected() } }
        )))
        await model?.refresh(iPad.id)

        #expect(model?.issues.isEmpty == true)
        #expect(model?.device(iPad.id)?.updateStatus == .available("27.3.1"))
    }

    @Test func handwrittenFieldsAreCleanedUp() {
        let model = DevicesViewModel(services: .stub())
        let device = Device(type: .iPad, name: "  ", modelIdentifier: " iPad14,5 ", installedVersion: "27,2")
        model.save(device)

        let saved = model.device(device.id)
        #expect(saved?.name == "iPad")
        #expect(saved?.modelIdentifier == "iPad14,5")
        #expect(saved?.installedVersion == "27.2")
    }

    @Test func aDeviceTakesThePlaceOfAnother() {
        let store = MemoryDeviceStore(["a", "b", "c", "d"].map { Device(type: .iPad, name: $0) })
        let model = DevicesViewModel(services: .stub(store: store))
        func names() -> String { model.devices.map(\.name).joined() }
        func move(_ name: String, to target: String) throws {
            let id = try #require(model.devices.first { $0.name == name }?.id)
            model.move(id, to: try #require(model.devices.first { $0.name == target }?.id))
        }
        #expect(throws: Never.self) {
            try move("a", to: "c")
            #expect(names() == "bcad")
            try move("d", to: "b")
            #expect(names() == "dbca")
            try move("b", to: "c")
            #expect(names() == "dcba")
            try move("c", to: "c")
            #expect(names() == "dcba")
        }
        model.move(UUID(), to: model.devices[0].id)
        #expect(names() == "dcba")
        // Al volver a abrir la app sigue igual, y editar uno no lo cambia de sitio.
        #expect(store.load()?.map(\.name).joined() == "dcba")
        var edited = model.devices[1]
        edited.name = "C"
        model.save(edited)
        #expect(names() == "dCba")
    }

    @Test func removedDevicesDisappearFromTheStore() {
        let store = MemoryDeviceStore([DemoData.iPhone(), DemoData.iPad(), DemoData.watch(), DemoData.computer()])
        let model = DevicesViewModel(services: .stub(store: store))
        model.remove(DemoData.iPad().id)
        #expect(store.load()?.map(\.type) == [.iPhone, .corosWatch, .computer])
    }

    // MARK: Modo demo

    @Test func demoModeNeverTouchesTheRealLibrary() async {
        let store = MemoryDeviceStore([Device(type: .iPad, name: "El de verdad")])
        let model = DevicesViewModel(isDemo: false) { $0 ? .demo() : .stub(store: store) }

        await model.setDemo(true)
        model.remove(DemoData.iPad().id)
        #expect(model.devices.count == DemoData.devices().count - 1)

        await model.setDemo(false)
        #expect(model.devices.map(\.name) == ["El de verdad"])
    }

    @Test func unreadableLibraryStartsFreshAndWarns() {
        struct BrokenStore: DeviceStoring {
            func load() throws -> [Device]? { throw ServiceError.unexpectedFormat }
            func save(_ devices: [Device]) {}
        }
        let model = DevicesViewModel(services: .stub(store: BrokenStore()))
        #expect(model.devices.count == 3)
        #expect(model.storageIssue != nil)
    }
}
