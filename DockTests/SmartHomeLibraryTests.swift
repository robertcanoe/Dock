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
        DevicesViewModel(services: .stub(store: MemoryDeviceStore([]), smartHome: home, secrets: secrets))
    }

    @Test func connectingAddsTheDevicesOfTheAccount() async throws {
        let secrets = MemorySecrets()
        let model = library(StubSmartHome([light(), light("otra")]), secrets: secrets)
        #expect(!model.isSmartHomeConnected)

        #expect(try await model.connectSmartHome(key: " sk-EU123\n") == 2)
        #expect(model.isSmartHomeConnected)
        #expect(secrets.read(DevicesViewModel.smartHomeKey) == "sk-EU123")
        #expect(model.devices.map(\.name) == ["luz comedor", "luz comedor"])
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

    @Test func syncingAgainKeepsNamesAndDoesNotDuplicate() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        var renamed = try #require(model.devices.first)
        renamed.name = "Lámpara"
        model.save(renamed)

        home.answer([light(on: true), light("nueva")])
        #expect(try await model.syncSmartHome() == 2)
        #expect(model.devices.map(\.name) == ["Lámpara", "luz comedor"])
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

        await model.send(device.home?.turning(on: true), to: device.id)
        #expect(home.commands == [["switch_led": .bool(true)]])
        #expect(model.devices[0].home?.isOn == true)

        home.fail(with: .tooManyRequests)
        await model.send(device.home?.turning(on: false), to: device.id)
        #expect(model.devices[0].home?.isOn == true)
        #expect(model.issues[device.id] == SmartHomeError.tooManyRequests.localizedDescription)
    }

    @Test func devicesThatLeaveTheAccountAreMarkedAsOffline() async throws {
        let home = StubSmartHome([light()])
        let model = library(home)
        _ = try await model.connectSmartHome(key: "sk-EU123")
        #expect(model.isOnline(model.devices[0]) == true)

        home.answer([])
        await model.refreshAll()
        #expect(model.isOnline(model.devices[0]) == false)
        #expect(model.issues[model.devices[0].id] == SmartHomeError.deviceNotFound.localizedDescription)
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
