import Foundation
import Testing
@testable import Dock

struct VacuumStateTests {
    private func robot(_ values: [String: Int], isOnline: Bool = true) -> VacuumState {
        VacuumState(dreameID: "1", model: "dreame.vacuum.r2492a", route: "10000", isOnline: isOnline, values: values)
    }

    @Test(arguments: [
        (["2.1": 1], .cleaning), (["2.1": 12], .cleaning), (["2.1": 97], .cleaning),
        (["2.1": 3], .paused), (["2.1": 5], .returning), (["2.1": 10], .returning),
        (["2.1": 6, "3.2": 1, "3.1": 70], .charging), (["2.1": 13, "3.2": 3], .docked),
        (["2.1": 9], .docked), (["2.1": 2], .idle), (["2.1": 4], .error), ([:], .idle)
    ] as [([String: Int], VacuumState.Activity)])
    func activityComesFromTheState(values: [String: Int], activity: VacuumState.Activity) {
        #expect(robot(values).activity == activity)
    }

    /// Un robot nuevo puede traer estados que Dock no conoce: entonces se mira lo demás.
    @Test(arguments: [
        (["2.1": 999, "4.1": 2], .cleaning), (["2.1": 999, "4.1": 3], .returning), (["4.1": 1], .paused),
        (["2.1": 999, "3.2": 1, "3.1": 40], .charging), (["2.1": 2, "3.2": 3], .docked), (["2.1": 999], .idle)
    ] as [([String: Int], VacuumState.Activity)])
    func unknownStatesFallBackToTheOtherProperties(values: [String: Int], activity: VacuumState.Activity) {
        #expect(robot(values).activity == activity)
    }

    /// Los más antiguos no avisan de que han terminado de cargar.
    @Test func aFullBatteryIsNotCharging() {
        let robot = robot(["2.1": 6, "3.2": 1, "3.1": 100])
        #expect(robot.activity == .docked)
        #expect(robot.battery?.state == .full)
    }

    @Test func batterySaysWhetherItIsCharging() throws {
        let charging = try #require(robot(["3.1": 62, "3.2": 1]).battery)
        #expect(charging.level == 62)
        #expect(charging.state == .charging)
        #expect(robot(["3.1": 62, "3.2": 2]).battery?.state == .unplugged)
        #expect(robot([:]).battery == nil)
    }

    @Test func faultsStopTheRobotButWarningsDoNot() throws {
        let stuck = robot(["2.1": 2, "2.2": 12])
        #expect(stuck.activity == .error)
        #expect(stuck.problem?.message.contains("cepillo principal") == true)

        let fullBag = robot(["2.1": 13, "2.2": 121])
        #expect(fullBag.activity == .docked)
        #expect(fullBag.problem?.isFault == false)
        #expect(fullBag.problem?.message.contains("bolsa") == true)
    }

    @Test func normalSituationsAreNotProblems() {
        #expect(robot(["2.2": 0]).problem == nil)
        #expect(robot(["2.2": 68]).problem == nil, "Quitar la mopa es parte de su lavado")
        #expect(robot(["2.2": 20, "3.2": 1]).problem == nil, "Con poca batería, pero cargando")
        #expect(robot(["2.2": 20, "3.2": 2]).problem != nil)
    }

    @Test func unknownProblemsKeepTheirCode() throws {
        let problem = try #require(robot(["2.2": 777]).problem)
        #expect(problem.isFault)
        #expect(problem.message.contains("777"))
    }

    // MARK: Órdenes

    @Test func everyCommandHasItsAction() {
        #expect(VacuumCommand.start.action == (2, 1))
        #expect(VacuumCommand.pause.action == (2, 2))
        #expect(VacuumCommand.dock.action == (3, 1))
        #expect(VacuumCommand.locate.action == (7, 1))
        #expect(Self.simple.allSatisfy { $0.inputs.isEmpty })

        let clean = VacuumCommand.clean([VacuumRoomTask(room: 6, times: 2, suction: 3, water: 1)])
        #expect(clean.action == (4, 1))
        #expect(clean.inputs.map(\.property) == [1, 10])
        #expect(clean.inputs.map(\.value) == [.number(18), .text(#"{"selects":[[6,2,3,1,1]]}"#)])
    }

    private static let simple: [VacuumCommand] = [.start, .pause, .dock, .locate]

    /// Limpiar unas habitaciones no se puede empezar con otra limpieza a medias.
    @Test(arguments: [(1, false), (3, false), (5, true), (6, true), (13, true), (2, true)])
    func roomsNeedARobotThatIsFree(state: Int, isAllowed: Bool) {
        #expect(robot(["2.1": state]).allows(.clean([VacuumRoomTask(room: 1)])) == isAllowed)
        #expect(!robot(["2.1": state]).allows(.clean([])))
    }

    @Test(arguments: [
        (1, [.pause, .dock, .locate]), (3, [.start, .dock, .locate]), (5, [.start, .pause, .locate]),
        (13, [.start, .locate]), (2, [.start, .dock, .locate]), (4, [.start, .dock, .locate])
    ] as [(Int, [VacuumCommand])])
    func onlyUsefulCommandsAreAllowed(state: Int, commands: [VacuumCommand]) {
        #expect(Self.simple.filter(robot(["2.1": state]).allows) == commands)
        #expect(Self.simple.filter(robot(["2.1": state], isOnline: false).allows).isEmpty)
    }

    @Test func commandsShowTheirExpectedResult() {
        let docked = robot(["2.1": 13, "4.2": 40, "4.3": 31])
        let cleaning = docked.applying(.start)
        #expect(cleaning.activity == .cleaning)
        #expect(cleaning[.cleanedArea] == 0)
        #expect(docked.applying(.clean([VacuumRoomTask(room: 1)])) == cleaning)
        #expect(cleaning.applying(.pause).activity == .paused)
        #expect(cleaning.applying(.dock).activity == .returning)
        #expect(docked.applying(.locate) == docked)
        // Al reanudar se sigue contando desde donde iba.
        #expect(robot(["2.1": 3, "4.3": 12]).applying(.start)[.cleanedArea] == 12)
        #expect(robot(["2.1": 4, "2.2": 12]).applying(.start).activity == .cleaning)
    }
}
