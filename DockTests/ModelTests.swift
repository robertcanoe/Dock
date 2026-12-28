import Foundation
import Testing
@testable import Dock

struct ModelTests {
    @Test func batteryLevelIsClampedToPercentage() {
        #expect(BatteryInfo(level: 140).level == 100)
        #expect(BatteryInfo(level: -1).level == 0)
    }

    @Test func lowBatteryIsNotReportedWhileCharging() {
        #expect(BatteryInfo(level: 15, state: .unplugged).isLow)
        #expect(!BatteryInfo(level: 15, state: .charging).isLow)
        #expect(!BatteryInfo(level: 21, state: .unplugged).isLow)
    }

    @Test func readingsOlderThanAnHourAreOutdated() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(!BatteryInfo(level: 50, readAt: now.addingTimeInterval(-3000)).isOutdated(now: now))
        #expect(BatteryInfo(level: 50, readAt: now.addingTimeInterval(-4000)).isOutdated(now: now))
    }

    @Test func updateStatusComparesInstalledWithLatest() {
        var device = Device(type: .iPad, name: "Mi iPad")
        #expect(device.updateStatus == .notConfigured)

        device.installedVersion = "27.2"
        #expect(device.updateStatus == .notConfigured, "Sin modelo no se puede buscar su última versión")

        device.modelIdentifier = "iPad14,5"
        #expect(device.updateStatus == .unknown)

        device.update = UpdateInfo(latestVersion: "27.3.1")
        #expect(device.updateStatus == .available("27.3.1"))
        #expect(device.hasPendingUpdate)

        device.installedVersion = "27.3.1"
        #expect(device.updateStatus == .upToDate)
        #expect(!device.hasPendingUpdate)
    }

    @Test func newerInstalledVersionCountsAsUpToDate() {
        // Una beta instalada puede ir por delante de la última versión pública.
        #expect(UpdateInfo(latestVersion: "27.3.1").status(installed: "27.4") == .upToDate)
    }

    @Test func computersDoNotTrackUpdates() {
        #expect(Device(type: .computer, name: "PC Casa").updateStatus == nil)
    }

    @Test func devicesSurviveAJSONRoundTrip() throws {
        let devices = DemoData.devices(now: Date(timeIntervalSince1970: 1_800_000_000))
        let data = try JSONEncoder().encode(devices)
        #expect(try JSONDecoder().decode([Device].self, from: data) == devices)
    }

    @Test func roundedBatteryLevelsAreMarked() {
        #expect(BatteryInfo(level: 27).percentage == 27.formatted(.percent))
        #expect(BatteryInfo(level: 25, isRounded: true).percentage == "≈" + 25.formatted(.percent))
    }

    @Test func everyDeviceGetsItsOwnImage() {
        #expect(DemoData.devices().map(\.artwork) == [
            .iPhone, .iPadMini, .corosWatch, .linuxPC, .bulbOn, .airConditionerOn, .chimeOff, .robotOn,
            .starlinkMini
        ])
        #expect(Device(type: .iPad, name: "Mi iPad").artwork == .iPad)
        #expect(Device(type: .iPad, name: "Mi iPad mini").artwork == .iPadMini)
        // Con un modelo elegido, el nombre ya no cuenta.
        #expect(Device(type: .iPad, name: "Mini", modelName: "iPad Air 11\" (M3)").artwork == .iPad)
        #expect(Set(RemoteHost.Kind.allCases.map(\.artwork)).count == RemoteHost.Kind.allCases.count)
        // En la ficha, la antena sale con su router, si tiene más de uno.
        var starlink = DemoData.starlink()
        #expect(starlink.scene == .starlinkMesh)
        starlink.starlink?.hasMesh = false
        #expect(starlink.scene == .starlinkMini)
        #expect(DemoData.vacuum().scene == .robotOn)
    }

    @Test func demoDataCoversEveryDeviceType() {
        let devices = DemoData.devices()
        #expect(Set(devices.map(\.type)) == Set(DeviceType.allCases))
        #expect(Set(devices.map(\.id)).count == devices.count)
    }
}
