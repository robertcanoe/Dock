import Testing
@testable import Dock

@MainActor
struct DevicesViewModelTests {
    private let model = DevicesViewModel(devices: DemoData.devices())

    @Test func pendingUpdatesOnlyIncludesOutdatedDevices() {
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
        #expect(model.devices(matching: query).count == count)
    }
}
