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
        ("", 4),
        ("mi ip", 2),
        ("PACE", 1),
        ("ordenador", 1),
        ("iPad14,5", 1),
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

    @Test func handwrittenFieldsAreCleanedUp() {
        let model = DevicesViewModel(services: .stub())
        let device = Device(type: .iPad, name: "  ", modelIdentifier: " iPad14,5 ", installedVersion: "27,2")
        model.save(device)

        let saved = model.device(device.id)
        #expect(saved?.name == "iPad")
        #expect(saved?.modelIdentifier == "iPad14,5")
        #expect(saved?.installedVersion == "27.2")
    }

    @Test func removedDevicesDisappearFromTheStore() {
        let store = MemoryDeviceStore(DemoData.devices())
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
        #expect(model.devices.count == 3)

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
