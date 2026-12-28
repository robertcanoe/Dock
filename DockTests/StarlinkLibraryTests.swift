import Foundation
import Testing
@testable import Dock

@MainActor
struct StarlinkLibraryTests {
    private static let session = StarlinkSession(cookies: ["Starlink.Com.Sso": "larga"], email: "ana@ejemplo.com")

    private func library(
        _ starlink: StubStarlink, network: StubNetwork = StubNetwork(), secrets: MemorySecrets = MemorySecrets(),
        store: MemoryDeviceStore = MemoryDeviceStore([])
    ) -> DevicesViewModel {
        let services = DockServices.stub(store: store, starlink: starlink, network: network, secrets: secrets)
        let model = DevicesViewModel(services: services)
        model.retryDelay = .zero
        model.networkSettling = .zero
        return model
    }

    /// Biblioteca con la antena ya encontrada en casa.
    private func found(
        _ starlink: StubStarlink, network: StubNetwork = StubNetwork()
    ) async throws -> (model: DevicesViewModel, id: Device.ID) {
        let model = library(starlink, network: network)
        try await model.findStarlink()
        return (model, try #require(model.devices.first?.id))
    }

    private func dish(_ id: Device.ID, in model: DevicesViewModel) throws -> StarlinkState {
        try #require(model.device(id)?.starlink)
    }

    private func connection(_ id: Device.ID, in model: DevicesViewModel) throws -> DeviceConnection? {
        model.connection(of: try #require(model.device(id)))
    }

    // MARK: Añadirla

    @Test func theDishIsFoundAtHomeWithoutAnAccount() async throws {
        let starlink = StubStarlink()
        var status = StarlinkStatus()
        status.hardware = "mini1_prod1"
        starlink.answer(status)
        let (model, id) = try await found(starlink)

        let device = try #require(model.device(id))
        #expect(device.type == .starlink)
        #expect(device.name == "Starlink")
        #expect(device.modelName == "Starlink Mini")
        #expect(device.artwork == .starlinkMini)
        #expect(try dish(id, in: model).access == .automatic)
        #expect(try dish(id, in: model).route == .local)
        #expect(try connection(id, in: model) == .online)
        #expect(model.starlinkAccount == nil)

        // Buscarla otra vez no la repite.
        try await model.findStarlink()
        #expect(model.devices.count == 1)
    }

    @Test func aDishThatDoesNotAnswerIsNotAdded() async {
        let starlink = StubStarlink()
        starlink.fail(.local, with: StarlinkError.notAtHome)
        let model = library(starlink)
        await #expect(throws: StarlinkError.notAtHome) { try await model.findStarlink() }
        #expect(model.devices.isEmpty)
        // Insiste un poco, por si iOS está preguntando si Dock puede usar la red local.
        #expect(starlink.asked == [.local, .local, .local])
    }

    @Test func theSearchWaitsForThePermissionToUseTheLocalNetwork() async throws {
        let starlink = StubStarlink()
        starlink.fail(.local, with: StarlinkError.notAtHome)
        let model = library(starlink)
        model.retryDelay = .milliseconds(50)
        let search = Task { try await model.findStarlink() }
        while starlink.asked.isEmpty { await Task.yield() }
        starlink.fail(.local, with: nil)
        try await search.value
        #expect(model.devices.map(\.type) == [.starlink])
    }

    @Test func signingInAddsTheDishesOfTheAccount() async throws {
        let secrets = MemorySecrets()
        let starlink = StubStarlink(secrets: secrets)
        starlink.list(StarlinkListing(dishID: "ut01", routerID: "Router-01", name: "Casa"), StarlinkListing(dishID: "ut02"))
        let model = library(starlink, secrets: secrets)
        try await model.findStarlink()

        #expect(try await model.connectStarlink(with: Self.session) == 2)
        #expect(model.starlinkAccount == "ana@ejemplo.com")
        // La que ya estaba se queda con su nombre.
        #expect(model.devices.map(\.name) == ["Starlink", "Starlink"])
        #expect(model.devices.compactMap(\.starlink?.dishID) == ["ut01", "ut02"])

        // La próxima vez que se abra la app no hay que volver a entrar.
        #expect(DevicesViewModel(services: .stub(secrets: secrets)).starlinkAccount == "ana@ejemplo.com")

        // Al salir de la cuenta, las antenas se quedan: en casa se siguen viendo.
        try model.disconnectStarlink()
        #expect(model.starlinkAccount == nil)
        #expect(secrets.read(StarlinkSession.secretName) == nil)
        #expect(model.devices.count == 2)
    }

    @Test func aSessionThatDoesNotWorkChangesNothing() async {
        let model = library(StubStarlink())
        await #expect(throws: ServiceError.http(403)) {
            try await model.connectStarlink(with: StarlinkSession(cookies: [:]))
        }
        #expect(model.starlinkAccount == nil)
        #expect(model.devices.isEmpty)
    }

    /// Starlink completa la sesión en varios saltos: la primera que se ve en la página puede no valer todavía.
    @Test func signingInInsistsUntilTheSessionWorks() async {
        let secrets = MemorySecrets()
        let starlink = StubStarlink(secrets: secrets)
        starlink.list(StarlinkListing(dishID: "ut01"))
        starlink.refuseSignIn(times: 2)
        let model = library(starlink, secrets: secrets)
        let signIn = StarlinkSignIn()
        // Las dos primeras veces todavía se está escribiendo la contraseña.
        var reads = 0
        await signIn.run(in: model, pause: .zero) {
            reads += 1
            return reads > 2 ? StarlinkSession(cookies: ["Starlink.Com.Sso": "larga", "Pase": "\(reads)"]) : nil
        }
        #expect(reads == 5)
        #expect(signIn.issue == nil)
        #expect(model.starlinkAccount == "Conectada")
        #expect(model.devices.map(\.starlink?.dishID) == ["ut01"])
    }

    @Test(.timeLimit(.minutes(1)))
    func aSessionThatIsNeverAcceptedIsExplained() async throws {
        let secrets = MemorySecrets()
        let starlink = StubStarlink(secrets: secrets)
        starlink.list(StarlinkListing(dishID: "ut01"))
        starlink.refuseSignIn(times: .max)
        let model = library(starlink, secrets: secrets)
        let signIn = StarlinkSignIn()
        let running = Task { await signIn.run(in: model, pause: .milliseconds(1)) { Self.session } }
        while signIn.issue == nil { try await Task.sleep(for: .milliseconds(1)) }
        #expect(signIn.issue == "Dock no ha podido usar tu cuenta. El servidor ha respondido con un error (403).")
        #expect(!signIn.isChecking)

        // No se rinde: puede que en la página falte algún paso.
        starlink.refuseSignIn(times: 0)
        await running.value
        #expect(model.starlinkAccount == "ana@ejemplo.com")
    }

    @Test(.timeLimit(.minutes(1)))
    func anAccountWithoutDishesIsExplained() async throws {
        let secrets = MemorySecrets()
        let model = library(StubStarlink(secrets: secrets), secrets: secrets)
        let signIn = StarlinkSignIn()
        let running = Task { await signIn.run(in: model, pause: .milliseconds(1)) { Self.session } }
        while signIn.issue == nil { try await Task.sleep(for: .milliseconds(1)) }
        #expect(signIn.issue == "Has entrado, pero no se ha podido leer tu antena. "
            + "En tu cuenta de Starlink no hay ninguna antena.")
        // Al cerrar la hoja se deja de mirar.
        running.cancel()
        await running.value
    }

    // MARK: Automático, local y externo

    @Test func automaticAsksAtHomeFirst() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        await model.refresh(id)
        #expect(starlink.asked == [.local, .local])
        #expect(try dish(id, in: model).route == .local)
    }

    @Test func automaticAsksFromOutsideWhenNobodyAnswersAtHome() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        await model.refresh(id)
        #expect(starlink.asked == [.local, .local, .remote])
        #expect(try dish(id, in: model).route == .remote)
        #expect(try connection(id, in: model) == .online)
        #expect(model.issues[id] == nil)

        // Y al volver a casa, otra vez directamente.
        starlink.fail(.local, with: nil)
        await model.refresh(id)
        #expect(try dish(id, in: model).route == .local)
    }

    @Test(arguments: [
        (StarlinkAccess.automatic, [StarlinkRoute.local, .remote]), (.local, [.local]), (.remote, [.remote])
    ])
    func eachModeOnlyUsesItsRoutes(access: StarlinkAccess, routes: [StarlinkRoute]) async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        starlink.fail(.remote, with: StarlinkError.noDishes)
        await model.setAccess(access, for: id)

        #expect(Array(starlink.asked.dropFirst()) == routes)
        #expect(try dish(id, in: model).access == access)
        #expect(try connection(id, in: model) == .offline)
        let expected: StarlinkError = access == .local ? .notAtHome : .noDishes
        #expect(model.issues[id] == expected.localizedDescription)
    }

    /// Fuera de casa y sin cuenta no se sabe nada: se explica qué hace falta, sin decir que está apagada.
    @Test func awayWithoutAnAccountSaysWhatIsMissing() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        starlink.fail(.remote, with: StarlinkError.signedOut)
        await model.refresh(id)
        #expect(model.issues[id] == StarlinkError.awayWithoutAccount.localizedDescription)
        #expect(try dish(id, in: model).isLost == false)
        #expect(try connection(id, in: model) == .offline)
    }

    /// Al llegar a casa o al salir no hay que tocar nada.
    @Test func changingNetworkChecksTheDishAgain() async throws {
        let starlink = StubStarlink()
        let network = StubNetwork()
        let (model, id) = try await found(starlink, network: network)
        starlink.fail(.local, with: StarlinkError.notAtHome)

        // Los cambios llegan a ráfagas: cuenta el último.
        for _ in 0..<3 { network.onChange?() }
        for _ in 0..<200 where try dish(id, in: model).route != .remote { try await Task.sleep(for: .milliseconds(10)) }
        #expect(try dish(id, in: model).route == .remote)
        #expect(starlink.asked == [.local, .local, .remote])
    }

    // MARK: Cómo está

    @Test func aDishWithoutInternetIsOffline() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        var status = StarlinkStatus()
        status.outage = StarlinkOutage(cause: .obstructed, start: nil, duration: 3)
        starlink.answer(status)
        await model.refresh(id)
        #expect(try connection(id, in: model) == .offline)
        // Ha contestado: no es un fallo de Dock.
        #expect(model.issues[id] == nil)

        status.outage = nil
        status.suspension = 12
        starlink.answer(status)
        await model.refresh(id)
        #expect(try connection(id, in: model) == .offline)
    }

    /// Starlink contesta que no la encuentra: está apagada, no es que no se pueda preguntar.
    @Test func aLostDishKeepsWhatWasKnown() async throws {
        let starlink = StubStarlink()
        var status = StarlinkStatus()
        status.hardware = "rev4_prod1"
        starlink.answer(status)
        let (model, id) = try await found(starlink)
        let lastSeen = Date.now.addingTimeInterval(-3600)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        starlink.fail(.remote, with: StarlinkError.disconnected(lastSeen: lastSeen))
        await model.refresh(id)

        #expect(try dish(id, in: model).isLost)
        #expect(try dish(id, in: model).lastSeen == lastSeen)
        #expect(try dish(id, in: model).model == .standard)
        #expect(try connection(id, in: model) == .offline)
        #expect(model.issues[id] == nil)

        starlink.fail(.remote, with: nil)
        await model.refresh(id)
        #expect(try connection(id, in: model) == .online)
    }

    @Test func anExpiredSessionAsksToSignInAgain() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        starlink.fail(.remote, with: StarlinkError.expiredSession)
        await model.refresh(id)
        #expect(model.isStarlinkSessionExpired)

        // En casa no hace falta, así que sigue caducada hasta que conteste desde fuera.
        starlink.fail(.local, with: nil)
        await model.refresh(id)
        #expect(model.isStarlinkSessionExpired)
        #expect(try connection(id, in: model) == .online)
        starlink.fail(.remote, with: nil)
        await model.setAccess(.remote, for: id)
        #expect(!model.isStarlinkSessionExpired)
    }

    /// Un corte de un instante al volver a la app no pone la tarjeta en rojo.
    @Test func oneCutConnectionIsNotAFailure() async throws {
        let starlink = StubStarlink()
        let (model, id) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        starlink.fail(.remote, with: ServiceError.offline)
        model.retryDelay = .milliseconds(50)
        let refresh = Task { await model.refresh(id) }
        try await Task.sleep(for: .milliseconds(20))
        starlink.fail(.remote, with: nil)
        await refresh.value
        #expect(try connection(id, in: model) == .online)
    }

    @Test func eachRouteIsTestedOnItsOwn() async throws {
        let starlink = StubStarlink()
        let (model, _) = try await found(starlink)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        let results = await model.testStarlink()
        #expect(results.map(\.route) == [.local, .remote])
        #expect(results.map { $0.error as? StarlinkError } == [.notAtHome, nil])
    }

    // MARK: Ficha abierta

    /// Mientras conteste por la misma vía, no hace falta probar las demás ni escribir en el disco cada dos segundos.
    @Test func pollingIsLight() async throws {
        let starlink = StubStarlink()
        let store = MemoryDeviceStore([])
        let model = library(starlink, store: store)
        try await model.findStarlink()
        let id = try #require(model.devices.first?.id)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        await model.refresh(id)
        let saved = store.load()

        var status = StarlinkStatus()
        status.latency = 33
        starlink.answer(status)
        await model.pollStarlink(id)
        #expect(starlink.asked == [.local, .local, .remote, .remote])
        #expect(try dish(id, in: model).status.latency == 33)
        #expect(store.load() == saved)

        // Si deja de contestar, se prueban todas.
        starlink.fail(.remote, with: StarlinkError.expiredSession)
        starlink.fail(.local, with: nil)
        await model.pollStarlink(id)
        #expect(try dish(id, in: model).route == .local)
    }

    @Test func theSheetAsksForEachThingAtItsOwnPace() async throws {
        let secrets = MemorySecrets()
        let starlink = StubStarlink(secrets: secrets)
        starlink.list(StarlinkListing(dishID: "ut01", routerID: "Router-01"))
        let model = library(starlink, secrets: secrets)
        try await model.findStarlink()
        let id = try #require(model.devices.first?.id)

        let monitor = StarlinkMonitor()
        let start = Date.now
        await monitor.update(id, in: model, now: start)
        #expect(monitor.history?.samples.count == 1)
        #expect(monitor.skyMap?.size == 2)
        // En esta casa, el router no es de Starlink.
        #expect(monitor.wifi == nil)
        #expect(monitor.wifiIssue == StarlinkError.routerNotFound.localizedDescription)
        #expect(monitor.plan == nil, "Sin cuenta no hay plan que enseñar")

        // Desde fuera sí se sabe, y no hay que esperar a que toque.
        _ = try await model.connectStarlink(with: Self.session)
        await model.setAccess(.remote, for: id)
        await monitor.update(id, in: model, now: start.addingTimeInterval(2))
        #expect(monitor.wifi?.clients.map(\.name) == ["Tele"])
        #expect(monitor.wifiIssue == nil)
        #expect(monitor.plan?.name == "Residencial")

        // Con un solo router, la antena sale sola en su ficha.
        #expect(try dish(id, in: model).hasMesh == false)
        #expect(model.device(id)?.scene == model.device(id)?.artwork)

        // Un fallo no borra lo que ya se veía.
        starlink.fail(.remote, with: ServiceError.timedOut)
        starlink.fail(.local, with: StarlinkError.notAtHome)
        await monitor.update(id, in: model, now: start.addingTimeInterval(900))
        #expect(monitor.history != nil)
        #expect(monitor.wifi?.clients.count == 1)
    }

    /// Lo que se copia para pedir ayuda no puede decir de quién es la antena.
    @Test func theReportHasNoIdentifiers() async throws {
        let secrets = MemorySecrets()
        let starlink = StubStarlink(secrets: secrets)
        var status = StarlinkStatus()
        status.hardware = "mini1_prod1"
        status.alerts = [.weakSignal]
        starlink.answer(status)
        let model = library(starlink, secrets: secrets)
        try await model.findStarlink()
        _ = try await model.connectStarlink(with: Self.session)

        let report = model.devices.starlinkReport
        #expect(report.contains("mini1_prod1"))
        #expect(report.contains(#""access" : "automatic""#))
        for secret in ["ut01", "Router-01", "larga", "ana@ejemplo.com"] { #expect(!report.contains(secret)) }
    }

    /// Guardar el nombre no puede cambiar nada más de la antena.
    @Test func editingOnlyChangesTheName() async throws {
        let (model, id) = try await found(StubStarlink())
        var edited = try #require(model.device(id))
        edited.name = "Antena del tejado"
        edited.starlink = nil
        model.save(edited)
        #expect(model.device(id)?.name == "Antena del tejado")
        #expect(try dish(id, in: model).dishID == "ut01")
    }
}
