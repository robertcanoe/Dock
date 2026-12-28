import Foundation
import Testing
@testable import Dock

@MainActor
struct SmartHomeLibraryTests {
    private func light(_ id: String = "luz", on: Bool = false, isOnline: Bool = true) -> SmartHomeListing {
        SmartHomeListing(name: "luz comedor", state: SmartHomeState(
            tuyaID: id, category: "dj", kind: .light, isOnline: isOnline, values: ["switch_led": .bool(on)]
        ))
    }

    private func library(_ home: StubSmartHome, secrets: MemorySecrets = MemorySecrets()) -> DevicesViewModel {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([]), smartHome: home, secrets: secrets))
        model.confirmationDelay = .zero
        return model
    }

    @Test func connectingAddsTheDevicesOfTheAccount() async throws {
        let secrets = MemorySecrets()
        let model = library(StubSmartHome([light(), light("otra")]), secrets: secrets)
        #expect(!model.isSmartHomeConnected)

        #expect(try await model.connectSmartHome(key: " sk-EU123\n") == 2)
        #expect(model.isSmartHomeConnected)
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == "sk-EU123")
        #expect(model.devices.map(\.name) == ["Luz comedor", "Luz comedor"])
        #expect(model.devices.allSatisfy { $0.type == .smartHome && $0.modelName == "Luz" })
    }

    @Test func aKeyThatDoesNotWorkIsNotKept() async {
        let secrets = MemorySecrets()
        let home = StubSmartHome()
        home.fail(with: .rejectedKey)
        let model = library(home, secrets: secrets)

        await #expect(throws: SmartHomeError.rejectedKey) { try await model.connectSmartHome(key: "sk-EU000") }
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == nil)
        #expect(!model.isSmartHomeConnected)
        #expect(model.devices.isEmpty)
    }

    @Test func aNewKeyKeepsTheDevicesAndABadOneKeepsTheKey() async throws {
        let secrets = MemorySecrets()
        let home = StubSmartHome([light()])
        let model = library(home, secrets: secrets)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        let id = model.devices[0].id

        #expect(try await model.connectSmartHome(key: "sk-EU456") == 1)
        #expect(model.devices.map(\.id) == [id])
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == "sk-EU456")

        home.fail(with: .rejectedKey)
        await #expect(throws: SmartHomeError.rejectedKey) { try await model.connectSmartHome(key: "sk-EU000") }
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == "sk-EU456")
        #expect(model.isSmartHomeConnected)
    }

    @Test func syncingAgainKeepsNamesAndDoesNotDuplicate() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        var renamed = try #require(model.devices.first)
        renamed.name = "Lámpara"
        model.save(renamed)

        home.answer([light(on: true), light("nueva")])
        #expect(try await model.syncSmartHome() == 2)
        #expect(model.devices.map(\.name) == ["Lámpara", "Luz comedor"])
        #expect(model.devices[0].home?.isOn == true)
    }

    @Test func refreshingUpdatesButDoesNotBringBackRemovedDevices() async throws {
        let home = StubSmartHome([light(), light("quitada")])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        model.remove(model.devices[1].id)

        home.answer([light(on: true), light("quitada")])
        await model.refreshAll()
        #expect(model.devices.count == 1)
        #expect(model.devices[0].home?.isOn == true)
        #expect(!model.isRefreshing)
    }

    @Test func commandsShowUpAtOnceAndAreUndoneIfTheyFail() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        let device = try #require(model.devices.first)

        home.answer([light(on: true)])
        let command = model.control(device.id) { $0.turning(on: true) }
        #expect(model.devices[0].home?.isOn == true)
        await command?.value
        #expect(home.commands == [["switch_led": .bool(true)]])
        #expect(model.devices[0].home?.isOn == true)

        home.fail(with: .tooManyRequests)
        await model.control(device.id) { $0.turning(on: false) }?.value
        #expect(model.devices[0].home?.isOn == true)
        #expect(model.issues[device.id] == SmartHomeError.tooManyRequests.localizedDescription)
    }

    @Test func quickChangesTravelInASingleRequest() async throws {
        let climate = SmartHomeState(
            tuyaID: "aire", category: "kt", kind: .airConditioner, isOnline: true,
            values: ["switch": .bool(false), "temp_set": .number(21)]
        )
        let home = StubSmartHome([SmartHomeListing(name: "aire", state: climate)])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        let id = try #require(model.devices.first?.id)

        for _ in 1...3 {
            model.control(id, settling: .seconds(60)) { $0.settingTemperature(($0.targetTemperature ?? 0) + 1) }
        }
        #expect(model.devices[0].home?.targetTemperature == 24)
        #expect(home.commands.isEmpty)
        // La siguiente orden no espera y se lleva las que estaban pendientes.
        await model.control(id) { $0.turning(on: true) }?.value
        #expect(home.commands == [["temp_set": .number(24), "switch": .bool(true)]])
    }

    /// Una lectura que llega mientras la orden espera para mandarse traería el estado de antes.
    @Test func refreshingDoesNotUndoACommandOnItsWay() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        let id = model.devices[0].id

        model.control(id, settling: .seconds(60)) { $0.turning(on: true) }
        await model.refreshAll()
        await model.refresh(id)
        #expect(model.devices[0].home?.isOn == true)
    }

    @Test func afterACommandTheRealStateIsReadAgain() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        // La nube acepta la orden, pero la luz sigue apagada.
        await model.control(model.devices[0].id) { $0.turning(on: true) }?.value
        #expect(model.devices[0].home?.isOn == false)
        #expect(model.issues.isEmpty)
    }

    @Test func editingOnlyChangesTheNameAndTheKind() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        var edited = try #require(model.devices.first)
        edited.name = "Timbre"
        edited.home?.kind = .doorbell

        // Mientras se edita, alguien enciende el aparato.
        home.answer([light(on: true)])
        await model.refreshAll()
        model.save(edited)
        #expect(model.devices[0].name == "Timbre")
        #expect(model.devices[0].modelName == "Timbre")
        #expect(model.devices[0].home?.kind == .doorbell)
        #expect(model.devices[0].home?.isOn == true)
    }

    @Test func theReportHasNoSecretsNorIdentifiers() async throws {
        let model = library(StubSmartHome([light("bf0123456789")]))
        _ = try await model.connectSmartHome(key: "sk-EU123")
        let report = model.devices.smartHomeReport
        #expect(report.contains("switch_led"))
        #expect(report.contains("Luz comedor"))
        #expect(!report.contains("bf0123456789"))
        #expect(!report.contains("sk-EU123"))
    }

    @Test(arguments: [(LibraryFilter.all, 9), (.personal, 4), (.home, 5)])
    func filterSeparatesPersonalDevicesFromTheHome(filter: LibraryFilter, count: Int) {
        #expect(DemoData.devices().count(where: filter.includes) == count)
    }

    @Test func theConnectionCanBeTestedWithoutChangingAnything() async throws {
        let home = StubSmartHome([light(), light("otra")])
        let model = library(home)
        #expect(try await model.testSmartHome() == 2)
        #expect(model.devices.isEmpty)
        home.fail(with: .rejectedKey)
        await #expect(throws: SmartHomeError.rejectedKey) { try await model.testSmartHome() }
    }

    @Test func devicesThatLeaveTheAccountAreMarkedAsOffline() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        #expect(model.connection(of: model.devices[0]) == .online)

        home.answer([])
        await model.refreshAll()
        #expect(model.connection(of: model.devices[0]) == .offline)
        #expect(model.issues[model.devices[0].id] == SmartHomeError.deviceNotFound.localizedDescription)
    }

    /// Si Tuya falla, se sigue viendo lo último que se sabía, pero avisando.
    @Test func aFailedRefreshWarnsThatTheHomeMayBeOutdated() async throws {
        let home = StubSmartHome([light(on: true)])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        home.fail(with: .rejectedKey)
        await model.refreshAll()
        #expect(model.smartHomeIssue == SmartHomeError.rejectedKey.localizedDescription)
        #expect(model.devices[0].home?.isOn == true)
        #expect(model.connection(of: model.devices[0]) == .offline)

        home.answer([light(on: false)])
        await model.refreshAll()
        #expect(model.smartHomeIssue == nil)
        #expect(model.devices[0].home?.isOn == false)
        #expect(model.connection(of: model.devices[0]) == .online)
    }

    @Test func aCommandThatWorksTurnsTheDotGreenAgain() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        home.fail(with: .tooManyRequests)
        await model.refreshAll()
        #expect(model.connection(of: model.devices[0]) == .offline)

        home.answer([light(on: true)])
        await model.control(model.devices[0].id) { $0.turning(on: true) }?.value
        #expect(model.connection(of: model.devices[0]) == .online)
    }

    /// Conectado, pero con un problema: también se tiene que ver de un vistazo.
    @Test func aFaultTurnsTheDotRed() async throws {
        var climate = SmartHomeState(tuyaID: "aire", category: "kt", kind: .airConditioner, isOnline: true)
        climate.values = ["switch": .bool(true), "fault": .number(0)]
        let home = StubSmartHome([SmartHomeListing(name: "aire", state: climate)])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        #expect(model.connection(of: model.devices[0]) == .online)

        climate.values["fault"] = .number(4)
        home.answer([SmartHomeListing(name: "aire", state: climate)])
        await model.refreshAll()
        #expect(model.connection(of: model.devices[0]) == .offline)
    }

    @Test func disconnectingForgetsTheKeyAndTheDevices() async throws {
        let secrets = MemorySecrets()
        let model = library(StubSmartHome([light()]), secrets: secrets)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        model.save(Device(type: .iPad, name: "Mi iPad"))

        try model.disconnectSmartHome()
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == nil)
        #expect(!model.isSmartHomeConnected)
        #expect(model.devices.map(\.type) == [.iPad])
    }
}
