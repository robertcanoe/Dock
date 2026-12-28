import Foundation
import Testing
@testable import Dock

struct DeviceStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var store: FileDeviceStore { FileDeviceStore(url: folder.appending(path: "Dock/devices.json")) }

    @Test func returnsNilBeforeTheFirstSave() throws {
        #expect(try store.load() == nil)
    }

    @Test func savedDevicesAreReadBack() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let devices = DemoData.devices(now: Date(timeIntervalSince1970: 1_800_000_000))
        try store.save(devices)
        #expect(try store.load() == devices)
    }

    /// Al actualizar la app no se puede perder la biblioteca de quien ya la usaba.
    @Test func librariesFromTheFirstVersionStillOpen() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = """
        [{"id": "D00C0000-0000-0000-0000-000000000001", "type": "iPad", "name": "Mi iPad mini", "installedVersion": "27.2"},
         {"id": "D00C0000-0000-0000-0000-000000000002", "type": "corosWatch", "name": "COROS PACE 3",
          "battery": {"level": 94, "state": "unknown", "readAt": 820092000}}]
        """
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.url)

        let devices = try #require(try store.load())
        #expect(devices.map(\.name) == ["Mi iPad mini", "COROS PACE 3"])
        #expect(devices[1].battery?.level == 94)
    }

    /// Biblioteca guardada por la primera versión con Smart Life. Lo que se añada después a estos tipos tiene
    /// que ser opcional, o el usuario perdería sus dispositivos al actualizar.
    @Test func librariesFromTheFirstVersionWithSmartLifeStillOpen() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = """
        [{"id": "D00C0000-0000-0000-0000-000000000003", "type": "smartHome", "name": "Luz comedor", "modelName": "Luz",
          "home": {"tuyaID": "bf01", "category": "dj", "kind": "light", "isOnline": true, "lastOnline": 820092000,
                   "hasFirmwareUpdate": false, "values": {"switch_led": true, "bright_value": 1000, "work_mode": "white"},
                   "properties": [{"code": "bright_value", "type": "value", "isWritable": true, "minimum": 10,
                                   "maximum": 1000, "step": 1, "scale": 0, "options": []}]}},
         {"id": "D00C0000-0000-0000-0000-000000000004", "type": "corosWatch", "name": "COROS PACE 3",
          "installedVersion": "3.2208.0", "coros": {"model": "pace3", "reportedVersion": "3.2208.0"}}]
        """
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.url)

        let devices = try #require(try store.load())
        #expect(devices[0].home?.isOn == true)
        #expect(devices[0].home?.brightness == 1)
        #expect(devices[1].coros?.reportedVersion == "3.2208.0")
    }

    /// Biblioteca guardada por la primera versión con robots. Vale lo mismo que en la anterior.
    @Test func librariesFromTheFirstVersionWithRobotsStillOpen() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = """
        [{"id": "D00C0000-0000-0000-0000-000000000005", "type": "vacuum", "name": "Conga", "modelName": "Dreame L40 Ultra",
          "vacuum": {"dreameID": "1", "model": "dreame.vacuum.r2492a", "route": "10000", "isOnline": true,
                     "lastOnline": 820092000, "values": {"2.1": 13, "3.1": 100, "4.3": 42}}}]
        """
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.url)

        let robot = try #require(try store.load()?.first?.vacuum)
        #expect(robot.activity == .docked)
        #expect(robot[.cleanedArea] == 42)
    }

    @Test func librariesFromTheFirstVersionWithStarlinkStillOpen() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = """
        [{"id": "D00C0000-0000-0000-0000-000000000009", "type": "starlink", "name": "Starlink", "modelName": "Starlink Mini",
          "starlink": {"dishID": "ut01", "routerID": "Router-01", "access": "automatic", "route": "remote", "isLost": false,
                       "lastSeen": 820092000, "hasMesh": true,
                       "status": {"hardware": "mini1_panda_prod1", "latency": 25, "signal": "good", "alerts": [17],
                                  "outage": {"cause": 6, "start": 820092000, "duration": 3},
                                  "update": {"phase": 1, "rebootHour": 3}, "snowMelt": 0}}}]
        """
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.url)

        let dish = try #require(try store.load()?.first?.starlink)
        #expect(dish.model == .mini)
        #expect(dish.route == .remote)
        #expect(dish.status.alerts == [.weakSignal])
        #expect(dish.status.outage?.cause == .obstructed)
        #expect(!dish.isOnline)
    }

    @Test func unreadableFileIsKeptAsBackup() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.save([])
        try Data("no es JSON".utf8).write(to: store.url)

        #expect(throws: DecodingError.self) { try store.load() }
        try store.save(DemoData.devices())
        let backup = try String(contentsOf: store.url.appendingPathExtension("bak"), encoding: .utf8)
        #expect(backup == "no es JSON")
    }
}
