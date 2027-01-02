import Foundation
import Testing
@testable import Dock

@MainActor
struct VacuumMapLibraryTests {
    private func robot(_ values: [String: Int]) -> VacuumState {
        VacuumState(dreameID: "1", model: "dreame.vacuum.x", route: "1", isOnline: true, values: values)
    }

    private func library(_ values: [String: Int], _ cloud: StubVacuums) throws -> (model: DevicesViewModel, id: Device.ID) {
        let device = Device(type: .vacuum, name: "Conga", vacuum: robot(values))
        let store = MemoryDeviceStore([device])
        let model = DevicesViewModel(services: .stub(store: store, vacuums: cloud))
        model.confirmationDelay = .zero
        return (model, device.id)
    }

    private var house: VacuumMap { get throws { try VacuumMapDecoder.map(from: DemoData.vacuumMap) } }

    @Test func onlyTheChosenRoomsAreCleaned() async throws {
        let cloud = StubVacuums()
        cloud.answerMap(.success(try house))
        let (model, id) = try library(["2.1": 13, "4.4": 0, "4.5": 3], cloud)
        let monitor = VacuumMapMonitor()
        await monitor.follow(id, in: model)
        #expect(monitor.map?.rooms.count == 7)
        // En la base no cambia nada: con pedirlo una vez basta.
        #expect(cloud.mapCount == 1)

        // Sin ninguna elegida no hay nada que limpiar.
        monitor.cleanSelection(with: id, in: model)
        #expect(cloud.commands.isEmpty)

        monitor.toggle(3)
        monitor.toggle(1)
        monitor.toggle(1)
        #expect(monitor.selection == [3])
        #expect(monitor.names(of: monitor.selection) == "Baño")
        monitor.cleanSelection(with: id, in: model)
        #expect(model.device(id)?.vacuum?.activity == .cleaning)
        #expect(monitor.selection.isEmpty)
        // El mapa todavía cuenta la limpieza anterior, pero ya se sabe qué va a limpiar.
        #expect(monitor.activeRooms == [3])
        #expect(monitor.map?.path.isEmpty == true)
        while cloud.commands.isEmpty { await Task.yield() }
        // Con los ajustes que tiene esa habitación en Dreamehome.
        #expect(cloud.commands == [.clean([VacuumRoomTask(room: 3, times: 1, suction: 2, water: 2)])])
    }

    @Test func theMapFollowsTheRobotWhileItMoves() async throws {
        let cloud = StubVacuums()
        cloud.answerMap(.success(try house))
        let (model, id) = try library(["2.1": 1], cloud)
        let monitor = VacuumMapMonitor()
        let following = Task { await monitor.follow(id, in: model) }
        while monitor.map == nil { await Task.yield() }
        #expect(monitor.activeRooms == [2])
        // Sigue pendiente hasta que se cierra la ficha.
        following.cancel()
        await following.value
        #expect(cloud.mapCount == 1)
    }

    @Test func aFailureIsExplainedOnlyIfThereIsNothingToShow() async throws {
        let cloud = StubVacuums()
        let (model, id) = try library(["2.1": 13], cloud)
        let monitor = VacuumMapMonitor()
        await monitor.refresh(id, in: model)
        #expect(monitor.issue == DreameError.noMap.localizedDescription)
        cloud.answerMap(.success(try house))
        await monitor.refresh(id, in: model)
        #expect(monitor.issue == nil)
        cloud.answerMap(.failure(.unconfirmed))
        await monitor.refresh(id, in: model)
        #expect(monitor.issue == nil)
        #expect(monitor.map != nil)
    }

    @Test func eachRoomIsCleanedWithItsSettingsOrTheRobots() throws {
        var map = try house
        map.activeRooms = []
        // Con ajustes por habitación, los suyos. El orden lo lleva el robot.
        let own = map.tasks(for: [1, 3], with: robot(["4.26": 1, "4.4": 0, "4.5": 1]))
        #expect(own == [VacuumRoomTask(room: 1, suction: 2), VacuumRoomTask(room: 3, suction: 2)])
        // Con ellos apagados, los del robot.
        let common = map.tasks(for: [1, 3], with: robot(["4.26": 0, "4.4": 0, "4.5": 1]))
        #expect(common == [VacuumRoomTask(room: 1, suction: 0, water: 1), VacuumRoomTask(room: 3, suction: 0, water: 1)])
        // Los robots que no los tienen limpian en el orden que se les dice.
        #expect(map.tasks(for: [3, 1, 99], with: robot([:])).map(\.order) == [1, 2])
    }
}
