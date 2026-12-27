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
