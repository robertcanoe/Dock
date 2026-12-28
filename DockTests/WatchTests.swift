import Foundation
import Testing
@testable import Dock

struct NearbyPeripheralTests {
    @Test(arguments: [
        ("COROS PACE 3 7F3A21", CorosModel.pace3),
        ("COROS PACE 4 Pro 01", .pace4Pro),
        ("COROS VERTIX 2S AB", .vertix2S),
        ("coros vertix 2 ab", .vertix2)
    ])
    func recognisesTheModelByName(name: String, model: CorosModel) {
        #expect(NearbyPeripheral(id: UUID(), name: name).corosModel == model)
    }

    @Test func unknownCorosModelsAreStillCoros() {
        let peripheral = NearbyPeripheral(id: UUID(), name: "COROS XYZ 9")
        #expect(peripheral.isCoros)
        #expect(peripheral.corosModel == nil)
        #expect(!NearbyPeripheral(id: UUID(), name: "HRM-Dual").isCoros)
    }

    @Test func listsCorosFirstThenConnectedThenStrongestSignal() {
        var list: [NearbyPeripheral] = []
        list.merge(NearbyPeripheral(id: UUID(), name: "Lejano", signal: -90))
        list.merge(NearbyPeripheral(id: UUID(), name: "Cercano", signal: -40))
        list.merge(NearbyPeripheral(id: UUID(), name: "Conectado", isConnectedToPhone: true))
        list.merge(NearbyPeripheral(id: UUID(), name: "COROS PACE 3", signal: -95))
        #expect(list.map(\.name) == ["COROS PACE 3", "Conectado", "Cercano", "Lejano"])
    }

    @Test func repeatedAdvertisementsUpdateTheSameEntry() {
        let id = UUID()
        var list: [NearbyPeripheral] = []
        list.merge(NearbyPeripheral(id: id, name: "COROS", isConnectedToPhone: true, hasBatteryService: true))
        list.merge(NearbyPeripheral(id: id, name: "COROS PACE 3", signal: -50))
        #expect(list == [NearbyPeripheral(
            id: id, name: "COROS PACE 3", signal: -50, isConnectedToPhone: true, hasBatteryService: true
        )])
    }

    @Test func aDeviceWithTwoSignalsIsListedOnce() {
        var list: [NearbyPeripheral] = []
        for name in ["LE-Cascos", "Cascos", "LE-Cascos", "LE_Altavoz"] {
            list.merge(NearbyPeripheral(id: UUID(), name: name, signal: -60))
        }
        #expect(Set(list.map(\.name)) == ["Cascos", "LE_Altavoz"])
    }

    /// Es un texto libre: solo vale si trae una versión como las que publica COROS.
    @Test(arguments: [
        ("3.2208.0", "3.2208.0"), ("V3.0808.0\0", "3.0808.0"), ("PACE 3_3.1908.0", "3.1908.0"),
        ("1.2.3", nil), ("5.3.3.2208.0", nil), ("nRF52840", nil), ("", nil)
    ] as [(String, String?)])
    func firmwareRevisionNeedsTheFormatOfCoros(text: String, version: String?) {
        #expect(FirmwareRevisionCharacteristic.version(from: Data(text.utf8)) == version)
    }

    @Test func batteryLevelIsASingleByteUpTo100() {
        #expect(BatteryLevelCharacteristic.level(from: Data([64])) == 64)
        #expect(BatteryLevelCharacteristic.level(from: Data([0])) == 0)
        #expect(BatteryLevelCharacteristic.level(from: Data([100, 1])) == 100)
        #expect(BatteryLevelCharacteristic.level(from: Data([101])) == nil)
        #expect(BatteryLevelCharacteristic.level(from: Data()) == nil)
        #expect(BatteryLevelCharacteristic.level(from: nil) == nil)
    }
}

@MainActor
struct WatchLibraryTests {
    private let watch = StubWatchService()
    private let pace = NearbyPeripheral(id: UUID(), name: "COROS PACE 3 7F3A21", signal: -50)

    @Test func linkingUsesTheUnconfiguredWatch() throws {
        let model = DevicesViewModel(services: .stub(watch: watch))
        model.link(pace)

        #expect(model.devices.count == 3)
        let device = try #require(model.linkedDevice(for: pace.id))
        #expect(device.coros?.watch?.name == pace.name)
        #expect(device.coros?.model == .pace3)
        #expect(watch.connected == [pace.id])
    }

    @Test func linkingASecondWatchAddsAnotherDevice() {
        let model = DevicesViewModel(services: .stub(watch: watch))
        model.link(pace)
        model.link(pace)
        model.link(NearbyPeripheral(id: UUID(), name: "COROS NOMAD 01"))
        #expect(model.devices.filter { $0.type == .corosWatch }.count == 2)
    }

    /// Unos auriculares no son un reloj: solo se guarda lo que de verdad da su batería.
    @Test func unknownDevicesAreSavedWhenTheirBatteryArrives() throws {
        let store = MemoryDeviceStore([])
        let model = DevicesViewModel(services: .stub(store: store, watch: watch))
        let unknown = NearbyPeripheral(id: UUID(), name: "Cascos")
        model.link(unknown)
        #expect(watch.connected == [unknown.id])
        #expect(model.devices.isEmpty)

        watch.onBatteryLevel?(unknown.id, 40)
        #expect(model.linkedDevice(for: unknown.id)?.battery?.level == 40)
        #expect(model.devices.count == 1)
    }

    @Test func linkingKeepsTheModelChosenByHand() {
        let device = Device(type: .corosWatch, name: "Reloj", coros: CorosConfiguration(model: .nomad))
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([device]), watch: watch))
        model.link(pace)
        #expect(model.device(device.id)?.coros?.model == .nomad)
    }

    @Test func batteryReadingsAreSavedWithTheirTime() throws {
        let store = MemoryDeviceStore()
        let model = DevicesViewModel(services: .stub(store: store, watch: watch))
        model.link(pace)
        watch.onBatteryLevel?(pace.id, 71)
        watch.onBatteryLevel?(UUID(), 12)

        let saved = try #require(store.load()?.first { $0.type == .corosWatch }?.battery)
        #expect(saved.level == 71)
        #expect(abs(saved.readAt.timeIntervalSinceNow) < 5)
    }

    private var outdatedWatch: Device {
        Device(
            type: .corosWatch, name: "Reloj", installedVersion: "3.1908.0",
            update: UpdateInfo(latestVersion: "3.2208.0"),
            coros: CorosConfiguration(model: .pace3, watch: .init(id: pace.id, name: pace.name))
        )
    }

    @Test func aWatchThatReportsItsFirmwareNeedsNoButton() throws {
        let store = MemoryDeviceStore([outdatedWatch])
        let model = DevicesViewModel(services: .stub(store: store, watch: watch))
        #expect(model.devices[0].confirmableVersion == "3.2208.0")

        // Recién conectado todavía lleva la antigua; tras actualizarlo, se vuelve a conectar con la nueva.
        watch.onFirmwareVersion?(pace.id, "3.1908.0")
        #expect(model.devices[0].updateStatus == .available("3.2208.0"))
        #expect(model.devices[0].confirmableVersion == nil)
        watch.onFirmwareVersion?(pace.id, "3.2208.0")
        #expect(model.devices[0].updateStatus == .upToDate)
        #expect(store.load()?.first?.installedVersion == "3.2208.0")
        watch.onFirmwareVersion?(UUID(), "9.0000.0")
        #expect(model.devices[0].installedVersion == "3.2208.0")
    }

    @Test func theFormDoesNotOverwriteWhatTheWatchSays() throws {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([outdatedWatch]), watch: watch))
        var edited = model.devices[0]
        edited.name = "Mi reloj"
        watch.onFirmwareVersion?(pace.id, "3.2208.0")
        model.save(edited)
        #expect(model.devices[0].name == "Mi reloj")
        #expect(model.devices[0].installedVersion == "3.2208.0")

        // Sin reloj vinculado, la versión vuelve a ser cosa del usuario.
        edited.coros?.watch = nil
        edited.installedVersion = "3.0000.0"
        model.save(edited)
        #expect(model.devices[0].coros?.reportedVersion == nil)
        #expect(model.devices[0].installedVersion == "3.0000.0")
    }

    /// Un reloj vinculado siempre tiene punto. Al abrir la app tarda un momento en conectar, y mientras
    /// tanto no puede salir en rojo.
    @Test(arguments: [
        (.connected, .online), (.outOfRange, .offline), (.failed("No"), .offline),
        (.connecting, .connecting), (.disconnected, .connecting)
    ] as [(WatchConnection, DeviceConnection)])
    func aLinkedWatchAlwaysHasADot(state: WatchConnection, dot: DeviceConnection) {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([outdatedWatch]), watch: watch))
        watch.state = state
        #expect(model.connection(of: model.devices[0]) == dot)
    }

    @Test(arguments: [BluetoothStatus.poweredOff, .unauthorized, .unsupported])
    func withoutBluetoothTheWatchIsOffline(status: BluetoothStatus) {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([outdatedWatch]), watch: watch))
        watch.status = status
        for state in [WatchConnection.disconnected, .connecting] {
            watch.state = state
            #expect(model.connection(of: model.devices[0]) == .offline)
        }
    }

    /// Al restaurar una copia en otro iPhone, Dock no pide permiso por su cuenta y no llega a conectar.
    @Test func withoutBluetoothPermissionTheWatchIsOffline() {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([outdatedWatch]), watch: watch))
        watch.status = .idle
        watch.wouldAskForPermission = true
        #expect(model.connection(of: model.devices[0]) == .offline)
    }

    @Test func theNewVersionCanBeConfirmedWithATap() {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([outdatedWatch]), watch: watch))
        model.markAsUpdated(model.devices[0].id)
        #expect(model.devices[0].installedVersion == "3.2208.0")
        #expect(model.devices[0].updateStatus == .upToDate)
        #expect(model.devices[0].confirmableVersion == nil)
    }

    @Test func refreshReconnectsAndChecksTheFirmware() async throws {
        let device = Device(
            type: .corosWatch, name: "Reloj", installedVersion: "3.1908.0",
            coros: CorosConfiguration(model: .pace3, watch: .init(id: pace.id, name: pace.name))
        )
        let model = DevicesViewModel(services: .stub(
            store: MemoryDeviceStore([device]),
            corosFirmware: StubCorosFirmware(result: .success("3.2108.0")),
            watch: watch
        ))
        await model.refresh(device.id)
        #expect(watch.connected == [pace.id])
        #expect(model.device(device.id)?.updateStatus == .available("3.2108.0"))
    }

    @Test func returningToTheAppReadsTheBatteryAgain() async {
        let device = Device(
            type: .corosWatch, name: "Reloj", coros: CorosConfiguration(watch: .init(id: pace.id, name: pace.name))
        )
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([device]), watch: watch))
        await model.becomeActive()
        await model.becomeActive(now: .now.addingTimeInterval(60))
        #expect(watch.connected == [pace.id, pace.id])
    }

    @Test func automaticChecksNeverTriggerThePermissionPrompt() async {
        let device = Device(
            type: .corosWatch, name: "Reloj", coros: CorosConfiguration(watch: .init(id: pace.id, name: pace.name))
        )
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([device]), watch: watch))
        watch.wouldAskForPermission = true
        await model.becomeActive()
        await model.becomeActive()
        #expect(watch.connected.isEmpty)
    }

    @Test func unlinkingOrRemovingDisconnects() throws {
        let model = DevicesViewModel(services: .stub(watch: watch))
        model.link(pace)
        watch.onBatteryLevel?(pace.id, 71)
        var device = try #require(model.linkedDevice(for: pace.id))
        device.coros?.watch = nil
        model.save(device)
        #expect(watch.disconnected == [pace.id])
        #expect(model.device(device.id)?.battery == nil, "La lectura era del reloj desvinculado")

        model.link(pace)
        model.remove(device.id)
        #expect(watch.disconnected == [pace.id, pace.id])
    }

    @Test func watchNeedsModelAndInstalledVersion() {
        var device = Device(type: .corosWatch, name: "Reloj", installedVersion: "3.1908.0")
        #expect(device.updateStatus == .notConfigured)
        device.coros = CorosConfiguration(model: .pace3)
        #expect(device.updateStatus == .unknown)
        device.installedVersion = nil
        #expect(device.updateStatus == .notConfigured)
    }
}
