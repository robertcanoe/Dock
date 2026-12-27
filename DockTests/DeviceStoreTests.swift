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
        #expect(devices[0].batteryFile == nil)
        #expect(devices[1].battery?.level == 94)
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
