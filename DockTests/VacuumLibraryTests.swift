import Foundation
import Testing
@testable import Dock

@MainActor
struct VacuumLibraryTests {
    private static let good = DreameCredentials(email: "ana@ejemplo.com", password: "buena")

    /// En la base (13), limpiando (1), pausado (3), volviendo (5)…
    private func robot(_ state: Int = 13, problem: Int = 0, isOnline: Bool = true, id: String = "1") -> VacuumListing {
        VacuumListing(name: "conga", modelName: "Dreame D9 Max Gen 2", state: VacuumState(
            dreameID: id, model: "dreame.vacuum.r2492a", route: "10000", isOnline: isOnline,
            values: ["2.1": state, "2.2": problem, "3.1": 90, "4.3": 20]
        ))
    }

    private func library(_ vacuums: StubVacuums, secrets: MemorySecrets = MemorySecrets()) -> DevicesViewModel {
        let model = DevicesViewModel(services: .stub(store: MemoryDeviceStore([]), vacuums: vacuums, secrets: secrets))
        model.confirmationDelay = .zero
        model.retryDelay = .zero
        return model
    }

    /// Biblioteca con la cuenta ya conectada.
    private func connected(_ vacuums: StubVacuums) async throws -> (model: DevicesViewModel, id: Device.ID) {
        let model = library(vacuums)
        _ = try await model.connectDreame(with: Self.good)
        return (model, try #require(model.devices.first?.id))
    }

    // MARK: Cuenta

    @Test func signingInAddsTheRobotsOfTheAccount() async throws {
        let secrets = MemorySecrets()
        let model = library(StubVacuums([robot(), robot(id: "2")], secrets: secrets), secrets: secrets)
        #expect(model.dreameAccount == nil)

        #expect(try await model.connectDreame(with: Self.good) == 2)
        #expect(model.dreameAccount == "ana@ejemplo.com")
        #expect(model.devices.map(\.type) == [.vacuum, .vacuum])
        #expect(model.devices[0].name == "Conga")
        #expect(model.devices[0].modelName == "Dreame D9 Max Gen 2")
        #expect(try await model.testDreame() == 2)

        // La próxima vez que se abra la app no hay que volver a entrar.
        let next = DevicesViewModel(services: .stub(secrets: secrets))
        #expect(next.dreameAccount == "ana@ejemplo.com")
    }

    @Test func aWrongPasswordChangesNothing() async {
        let model = library(StubVacuums([robot()]))
        await #expect(throws: DreameError.wrongCredentials(answer: nil)) {
            try await model.connectDreame(with: DreameCredentials(email: "ana@ejemplo.com", password: "mala"))
        }
        #expect(model.dreameAccount == nil)
        #expect(model.devices.isEmpty)
    }

    @Test func syncingAgainKeepsNamesAndDoesNotDuplicate() async throws {
        let vacuums = StubVacuums([robot()])
        let (model, id) = try await connected(vacuums)
        var renamed = try #require(model.device(id))
        renamed.name = "Aspirador"
        model.save(renamed)

        vacuums.answer([robot(1), robot(id: "nuevo")])
        #expect(try await model.syncVacuums() == 2)
        #expect(model.devices.map(\.name) == ["Aspirador", "Conga"])
        #expect(model.devices[0].vacuum?.activity == .cleaning)
    }

    @Test func signingOutForgetsTheSessionAndTheRobots() async throws {
        let secrets = MemorySecrets()
        let model = library(StubVacuums([robot()], secrets: secrets), secrets: secrets)
        _ = try await model.connectDreame(with: Self.good)
        model.save(Device(type: .iPad, name: "Mi iPad"))

        try model.disconnectDreame()
        #expect(secrets.read(DreameSession.secretName) == nil)
        #expect(model.dreameAccount == nil)
        #expect(model.devices.map(\.type) == [.iPad])
    }

    // MARK: Piloto

    @Test(arguments: [
        (13, 0, true, .online), (1, 0, true, .online), (13, 121, true, .online),
        (13, 0, false, .offline), (4, 0, true, .offline), (2, 12, true, .offline)
    ] as [(Int, Int, Bool, DeviceConnection)])
    func theDotIsRedWhenOfflineOrStuck(state: Int, problem: Int, isOnline: Bool, dot: DeviceConnection) async throws {
        let (model, id) = try await connected(StubVacuums([robot(state, problem: problem, isOnline: isOnline)]))
        #expect(try model.connection(of: #require(model.device(id))) == dot)
    }

    @Test func aFailedReadingTurnsTheDotRedAndKeepsWhatWasKnown() async throws {
        let vacuums = StubVacuums([robot(1)])
        let (model, id) = try await connected(vacuums)
        vacuums.failReading(with: DreameError.expiredSession)
        await model.refresh(id)
        #expect(model.connection(of: model.devices[0]) == .offline)
        #expect(model.devices[0].vacuum?.activity == .cleaning)
        #expect(model.vacuumIssue == DreameError.expiredSession.localizedDescription)
        #expect(model.issues[id] == DreameError.expiredSession.localizedDescription)
        #expect(!model.isRefreshing)

        vacuums.answer([robot(13)])
        await model.refreshAll()
        #expect(model.connection(of: model.devices[0]) == .online)
        #expect(model.vacuumIssue == nil)
        #expect(model.issues.isEmpty)
    }

    /// Al volver a la app, la primera consulta puede fallar aunque haya internet.
    @Test func anInterruptedReadingIsRepeatedBeforeTurningRed() async throws {
        let vacuums = StubVacuums([robot(1)])
        let (model, id) = try await connected(vacuums)
        vacuums.failReading(with: ServiceError.offline, once: true)
        await model.refresh(id)
        #expect(model.connection(of: model.devices[0]) == .online)
        #expect(model.vacuumIssue == nil)

        vacuums.failReading(with: ServiceError.offline)
        await model.refresh(id)
        #expect(model.connection(of: model.devices[0]) == .offline)
        #expect(model.vacuumIssue == ServiceError.offline.localizedDescription)
    }

    @Test func aRobotThatLeavesTheAccountIsOffline() async throws {
        let vacuums = StubVacuums([robot()])
        let (model, id) = try await connected(vacuums)
        vacuums.answer([])
        await model.refreshAll()
        #expect(model.connection(of: model.devices[0]) == .offline)
        #expect(model.issues[id] == DreameError.robotNotFound.localizedDescription)
    }

    /// La lista de robots no trae el área: si falla el detalle, se queda la que había.
    @Test func aPartialReadingKeepsTheRest() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, _) = try await connected(vacuums)
        var partial = robot(1)
        partial.state.values = ["2.1": 1]
        vacuums.answer([partial])
        await model.refreshAll()
        #expect(model.devices[0].vacuum?.activity == .cleaning)
        #expect(model.devices[0].vacuum?[.cleanedArea] == 20)
    }

    // MARK: Órdenes

    @Test func commandsShowUpAtOnceAndAreConfirmed() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        vacuums.answer([robot(12)])

        let command = model.send(.start, to: id)
        #expect(model.devices[0].vacuum?.activity == .cleaning)
        await command?.value
        #expect(vacuums.commands == [.start])
        #expect(model.devices[0].vacuum?[.state] == 12)
        #expect(model.issues.isEmpty)
    }

    /// El robot tarda en salir de la base: la primera lectura todavía lo da por parado.
    @Test func aSlowRobotIsGivenASecondChance() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        vacuums.answer([robot(13)], [robot(1)])
        await model.send(.start, to: id)?.value
        #expect(model.devices[0].vacuum?.activity == .cleaning)
    }

    /// Si al final no hace caso, se ve lo que está haciendo de verdad.
    @Test func aRobotThatIgnoresTheCommandShowsItsRealState() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        await model.send(.start, to: id)?.value
        #expect(model.devices[0].vacuum?.activity == .docked)
    }

    @Test func rejectedCommandsAreUndone() async throws {
        let vacuums = StubVacuums([robot(1)])
        let (model, id) = try await connected(vacuums)
        let error = DreameError.refused(code: 1, message: "no")
        vacuums.failSending(with: error)
        await model.send(.dock, to: id)?.value
        #expect(model.devices[0].vacuum?.activity == .cleaning)
        #expect(model.issues[id] == error.localizedDescription)
    }

    /// La nube deja de esperar al robot antes de que conteste, pero la orden le suele llegar.
    @Test func anUnconfirmedCommandOnlyWarnsIfNothingChanges() async throws {
        let vacuums = StubVacuums([robot(1)])
        let (model, id) = try await connected(vacuums)
        vacuums.failSending(with: .unconfirmed)
        vacuums.answer([robot(5)])
        await model.send(.dock, to: id)?.value
        #expect(model.devices[0].vacuum?.activity == .returning)
        #expect(model.issues.isEmpty)

        await model.send(.pause, to: id)?.value
        #expect(model.devices[0].vacuum?.activity == .returning)
        #expect(model.issues[id] == DreameError.unconfirmed.localizedDescription)
    }

    /// Si el robot contesta a una orden, es que ya se puede llegar a él.
    @Test func aCommandThatWorksTurnsTheDotGreenAgain() async throws {
        let vacuums = StubVacuums([robot(1)])
        let (model, id) = try await connected(vacuums)
        vacuums.failReading(with: ServiceError.offline)
        await model.refresh(id)
        #expect(model.connection(of: model.devices[0]) == .offline)

        vacuums.answer([robot(3)])
        await model.send(.pause, to: id)?.value
        #expect(model.connection(of: model.devices[0]) == .online)
    }

    @Test func locatingDoesNotChangeTheState() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        await model.send(.locate, to: id)?.value
        #expect(vacuums.commands == [.locate])
        #expect(model.devices[0].vacuum?.activity == .docked)
        #expect(model.issues.isEmpty)
    }

    @Test func theLastCommandWins() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        vacuums.answer([robot(3)])
        let first = model.send(.start, to: id)
        let second = model.send(.pause, to: id)
        await first?.value
        await second?.value
        #expect(Set(vacuums.commands) == [.start, .pause])
        #expect(model.devices[0].vacuum?.activity == .paused)
        #expect(model.issues.isEmpty)
    }

    @Test func impossibleCommandsAreNotSent() async throws {
        let vacuums = StubVacuums([robot(13, isOnline: false)])
        let (model, id) = try await connected(vacuums)
        #expect(model.send(.start, to: id) == nil)
        #expect(vacuums.commands.isEmpty)
    }

    @Test func theFormOnlyChangesTheName() async throws {
        let vacuums = StubVacuums([robot(13)])
        let (model, id) = try await connected(vacuums)
        var edited = try #require(model.device(id))
        edited.name = "Aspirador"
        vacuums.answer([robot(1)])
        await model.refreshAll()
        model.save(edited)
        #expect(model.devices[0].name == "Aspirador")
        #expect(model.devices[0].vacuum?.activity == .cleaning)
    }

    @Test func theReportHasNoPersonalData() async throws {
        let (model, _) = try await connected(StubVacuums([robot(12, id: "790160690")]))
        let report = model.devices.vacuumReport
        #expect(report.contains("dreame.vacuum.r2492a"))
        #expect(report.contains(#""2.1" : 12"#))
        #expect(!report.contains("790160690"))
        #expect(!report.contains("ana@ejemplo.com"))
    }
}
