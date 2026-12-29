import Foundation
import Testing
@testable import Dock

struct StarlinkServiceTests {
    private static let dishID = "ut01234567-89abcdef-01234567"
    private static let lines = #"""
    {"content": {"results": [
        {"serviceLineNumber": "SL-0", "accountReferenceId": "ACC-1", "nickname": "", "userTerminals": []},
        {"serviceLineNumber": "SL-1", "accountReferenceId": "ACC-1", "nickname": "Casa",
         "subscription": {"productDescription": "Residencial", "active": true},
         "userTerminals": [{"userTerminalId": "01234567-89abcdef-01234567", "nickname": null,
                            "routers": [{"routerId": "0100000000000000000000B2"},
                                        {"routerId": "0100000000000000000000A1"}]}]}
    ]}, "errors": []}
    """#
    private static let usage = #"""
    {"content": {"billingCyclesAnnotated": [
        {"startDate": "2026-11-09T00:00:00Z", "endDate": "2026-12-09T00:00:00Z", "totalAmountGB": 800.5},
        {"startDate": "2026-12-09T00:00:00Z", "endDate": "2027-01-09T00:00:00Z", "totalAmountGB": 412.25}
    ], "servicePlan": {"usageLimitGB": 100000}}}
    """#

    /// Tabla con el parte de otra antena, dos de esta y el del router.
    private static func reports(minutesAgo: Double) -> String {
        let time = (Date.now.timeIntervalSince1970 - minutesAgo * 60) * 1e9
        return """
        {"data": {"columnNamesByDeviceType": {"u": ["DeviceType", "UtcTimestampNs", "DeviceId", "DownlinkThroughput",
            "UplinkThroughput", "PingDropRateAvg", "PingLatencyMsAvg", "ObstructionPercentTime", "Uptime",
            "RunningSoftwareVersion"], "r": ["DeviceType", "UtcTimestampNs", "DeviceId"]},
         "values": [["u", \(Int(time)), "ut-otra", 1, 1, 0, 99, 0, 1, "otra"],
            ["u", \(Int(time - 1e12)), "\(dishID)", 1, 1, 0, 99, 0, 1, "vieja"],
            ["u", \(Int(time)), "\(dishID)", 11.5, 0.5, 0.01, 51, 1.5, 3600, "2026.12.09.mr90210"],
            ["r", \(Int(time)), "Router-0100000000000000000000A1"]]}}
        """
    }

    private func secrets(_ cookies: [String: String]? = ["Starlink.Com.Sso": "larga", "Starlink.Com.Access.V1": "viejo"])
        -> MemorySecrets {
        let secrets = MemorySecrets()
        if let cookies { secrets.save(StarlinkSession(cookies: cookies).secret, as: StarlinkSession.secretName) }
        return secrets
    }

    private func session(in secrets: MemorySecrets) -> StarlinkSession? {
        StarlinkSession(secret: secrets.read(StarlinkSession.secretName))
    }

    private static func json(_ text: String, status: Int = 200) -> HTTPResponse {
        HTTPResponse(data: Data(text.utf8), status: status)
    }

    /// Una casa y una cuenta en las que todo funciona. `override` cambia la respuesta que quiera el test.
    private func network(
        _ override: @escaping @Sendable (_ request: HTTPRequest, _ count: Int) throws -> HTTPResponse? = { _, _ in nil }
    ) -> ScriptedHTTPClient {
        ScriptedHTTPClient { request, count in
            if let answer = try override(request, count) { return answer }
            let url = request.url.absoluteString
            if url.contains("auth/user") {
                return HTTPResponse(
                    data: Data(#"{"email": "ana@ejemplo.com"}"#.utf8), status: 200,
                    cookies: ["Starlink.Com.Access.V1": "nuevo\(count)", "Caducada": nil]
                )
            }
            if url.contains("service-lines") { return Self.json(Self.lines) }
            if url.contains("data-usage") { return Self.json(Self.usage) }
            if url.contains("telemetry") { return Self.json(Self.reports(minutesAgo: 1)) }
            // La pregunta va en los últimos bytes, justo antes del cero.
            let question = request.body?.suffix(3).map { $0 } ?? []
            return switch question {
            case [0xE2, 0x3E, 0]: StarlinkAnswers.status
            case [0xFA, 0x3E, 0]: StarlinkAnswers.history
            case [0xC2, 0x7D, 0]: StarlinkAnswers.sky
            case [0xBC, 0x01, 0]: StarlinkAnswers.wifi
            default: StarlinkAnswers.clients
            }
        }
    }

    private let dish = StarlinkState(dishID: dishID, routerID: "Router-0100000000000000000000A1")

    // MARK: En casa

    @Test func atHomeTheDishAnswersWithoutAnAccount() async throws {
        let http = network()
        let service = StarlinkService(http: http, secrets: MemorySecrets())
        let reading = try await service.reading(of: nil, via: .local)

        #expect(reading.dishID == Self.dishID)
        #expect(reading.routerID == "Router-0100000000000000000000A1")
        #expect(reading.route == .local)
        #expect(reading.status.latency == 27.5)
        #expect(try await service.history(of: dish, via: .local).samples.count == 5)
        #expect(try await service.skyMap(of: dish, via: .local).size == 3)
        let wifi = try await service.wifi(of: dish, via: .local)
        #expect(wifi.networks.map(\.name) == ["Hogar", "Hogar rápido"])
        #expect(wifi.clients.count == 3)

        // Al router se le pregunta en su dirección y a la antena, en la suya. Nada sale de casa.
        let (antenna, router) = ("192.168.100.1", "192.168.1.1")
        #expect(http.requests.map { $0.url.host() } == [antenna, antenna, antenna, router, router])
        #expect(http.requests.allSatisfy { $0.isLocal && $0.headers["Cookie"] == nil })
    }

    /// Los nombres son un extra: si el router no los da, la lista de aparatos se ve igual.
    @Test func devicesAreShownWithoutTheSettingsOfTheRouter() async throws {
        let http = network { request, _ in
            guard request.body?.suffix(3).map({ $0 }) == [0xBC, 0x01, 0] else { return nil }
            return HTTPResponse(data: Data(), status: 200, headers: ["grpc-status": "7"])
        }
        let wifi = try await StarlinkService(http: http, secrets: MemorySecrets()).wifi(of: dish, via: .local)
        #expect(wifi.networks.isEmpty)
        #expect(wifi.clients.count == 3)
    }

    @Test func nobodyAnswersAwayFromHome() async {
        let http = ScriptedHTTPClient { _, _ in throw ServiceError.timedOut }
        let service = StarlinkService(http: http, secrets: MemorySecrets())
        await #expect(throws: StarlinkError.notAtHome) { try await service.reading(of: dish, via: .local) }
        await #expect(throws: StarlinkError.routerNotFound) { try await service.wifi(of: dish, via: .local) }
    }

    /// En casa de otra persona con Starlink contesta su antena, no la del usuario.
    @Test func anotherDishIsNotMine() async {
        let service = StarlinkService(http: network(), secrets: MemorySecrets())
        let mine = StarlinkState(dishID: "ut-la-mia")
        await #expect(throws: StarlinkError.notAtHome) { try await service.reading(of: mine, via: .local) }
    }

    // MARK: Desde fuera

    @Test func fromOutsideTheAccountAsksForMe() async throws {
        let http = network()
        let secrets = secrets()
        let service = StarlinkService(http: http, secrets: secrets)
        let reading = try await service.reading(of: dish, via: .remote)
        #expect(reading.route == .remote)
        #expect(reading.status.latency == 27.5)
        #expect(try await service.wifi(of: dish, via: .remote).clients.count == 3)

        let questions = http.requests(to: "/Handle")
        #expect(questions.count == 3)
        #expect(questions.allSatisfy { $0.url.host() == "starlink.com" })
        // Dice para quién es, y va con el pase recién renovado.
        let texts = questions.map { String(decoding: $0.body ?? Data(), as: UTF8.self) }
        #expect(texts[0].contains(Self.dishID))
        #expect(texts[1...].allSatisfy { $0.contains("Router-0100000000000000000000A1") })
        #expect(questions.allSatisfy { $0.headers["Cookie"] == "Starlink.Com.Access.V1=nuevo1; Starlink.Com.Sso=larga" })
        #expect(questions.allSatisfy { !$0.isLocal })
        // El pase sirve un rato: no se pide otro en cada pregunta.
        #expect(http.requests(to: "auth/user").count == 1)
        #expect(session(in: secrets)?.cookies["Starlink.Com.Access.V1"] == "nuevo1")
        #expect(session(in: secrets)?.email == "ana@ejemplo.com")
    }

    /// En un wifi mesh, el router que extiende la señal no contesta o solo conoce lo suyo: hay que dar con el principal.
    @Test(arguments: [false, true])
    func theMainRouterIsFoundInAMesh(extenderAnswers: Bool) async throws {
        let onlyItsOwn = ProtobufMessage.field(3002, ProtobufMessage.field(1, ProtobufMessage.field(1, "Suyo".utf8)))
        let http = network { request, _ in
            let body = String(decoding: request.body ?? Data(), as: UTF8.self)
            guard request.url.path().hasSuffix("Handle"), body.contains("B2") else { return nil }
            return extenderAnswers
                ? HTTPResponse(data: Data([0, 0, 0, 0, UInt8(onlyItsOwn.count)] + onlyItsOwn), status: 200)
                : HTTPResponse(data: Data(), status: 200, headers: ["grpc-status": "5"])
        }
        // La lista de la cuenta empieza por el que no es, y en Dock también estaba apuntado ese.
        let dish = StarlinkState(dishID: Self.dishID, routerID: "Router-0100000000000000000000B2")
        let wifi = try await StarlinkService(http: http, secrets: secrets()).wifi(of: dish, via: .remote)
        #expect(wifi.clients.count == 3)
        #expect(wifi.networks.count == 2)
    }

    @Test func aWifiWithoutStarlinkRoutersSaysSo() async {
        let http = network { request, _ in
            guard request.url.path().hasSuffix("Handle") else { return nil }
            return HTTPResponse(data: Data(), status: 200, headers: ["grpc-status": "5"])
        }
        await #expect(throws: StarlinkError.routerNotFound) {
            try await StarlinkService(http: http, secrets: secrets()).wifi(of: dish, via: .remote)
        }
    }

    @Test func aPassThatRunsOutEarlyIsRenewed() async throws {
        let http = network { request, count in
            request.url.path().hasSuffix("Handle") && count == 1 ? Self.json("", status: 401) : nil
        }
        let service = StarlinkService(http: http, secrets: secrets())
        #expect(try await service.reading(of: dish, via: .remote).status.latency == 27.5)
        #expect(http.requests(to: "auth/user").count == 2)
        #expect(http.requests(to: "/Handle").last?.headers["Cookie"]?.contains("nuevo2") == true)
    }

    @Test func anExpiredSessionIsNotMistakenForAnythingElse() async {
        let dead = network { request, _ in request.url.path().contains("auth") ? Self.json("", status: 401) : nil }
        await #expect(throws: StarlinkError.expiredSession) {
            try await StarlinkService(http: dead, secrets: secrets()).reading(of: dish, via: .remote)
        }
        // Tampoco si es la pregunta la que no se acepta nunca.
        let refused = network { request, _ in
            guard request.url.path().hasSuffix("Handle") else { return nil }
            return HTTPResponse(data: Data(), status: 200, headers: ["grpc-status": "16"])
        }
        await #expect(throws: StarlinkError.expiredSession) {
            try await StarlinkService(http: refused, secrets: secrets()).reading(of: dish, via: .remote)
        }
        await #expect(throws: StarlinkError.signedOut) {
            try await StarlinkService(http: network(), secrets: secrets(nil)).reading(of: dish, via: .remote)
        }
        await #expect(throws: ServiceError.offline) {
            let offline = ScriptedHTTPClient { _, _ in throw ServiceError.offline }
            return try await StarlinkService(http: offline, secrets: secrets()).reading(of: dish, via: .remote)
        }
    }

    /// Una pregunta que la nube no deja hacer no quiere decir que la antena esté apagada.
    @Test func theLastReportTellsIfTheDishIsStillThere() async throws {
        let refusal = HTTPResponse(
            data: Data(), status: 200, headers: ["grpc-status": "5", "grpc-message": "DEVICE_NOT_CONNECTED"]
        )
        func service(reportMinutesAgo minutes: Double) -> StarlinkService {
            StarlinkService(http: network { request, _ in
                if request.url.path().hasSuffix("Handle") { return refusal }
                return request.url.path().hasSuffix("telemetry") ? Self.json(Self.reports(minutesAgo: minutes)) : nil
            }, secrets: secrets())
        }

        let status = try await service(reportMinutesAgo: 2).reading(of: dish, via: .remote).status
        #expect(status.software == "2026.12.09.mr90210")
        #expect(status.latency == 51)
        #expect(status.download == 11_500_000)
        #expect(status.obstruction == 0.015)
        #expect(status.uptime == 3600)

        let error = await #expect(throws: StarlinkError.self) {
            try await service(reportMinutesAgo: 90).reading(of: dish, via: .remote)
        }
        guard case .disconnected(let lastSeen?) = error else {
            Issue.record("Tenía que decir desde cuándo no se sabe de ella, y ha dicho \(String(describing: error))")
            return
        }
        #expect(abs(lastSeen.timeIntervalSinceNow + 90 * 60) < 5)
    }

    @Test func withoutReportsTheRefusalIsExplained() async {
        func service(_ message: String) -> StarlinkService {
            StarlinkService(http: network { request, _ in
                if request.url.path().hasSuffix("telemetry") { return Self.json("", status: 500) }
                guard request.url.path().hasSuffix("Handle") else { return nil }
                return HTTPResponse(data: Data(), status: 200, headers: ["grpc-status": "7", "grpc-message": message])
            }, secrets: secrets())
        }
        await #expect(throws: StarlinkError.disconnected(lastSeen: nil)) {
            try await service("DEVICE_NOT_CONNECTED").reading(of: dish, via: .remote)
        }
        await #expect(throws: StarlinkError.refused(code: 7, message: "no")) {
            try await service("no").reading(of: dish, via: .remote)
        }
        await #expect(throws: StarlinkError.refused(code: 7, message: "no")) {
            try await service("no").history(of: dish, via: .remote)
        }
    }

    // MARK: Cuenta

    @Test func signingInKeepsTheSessionOnlyIfItWorks() async throws {
        let secrets = MemorySecrets()
        let session = StarlinkSession(cookies: ["Starlink.Com.Sso": "larga", "Caducada": "1"])
        #expect(session.isComplete)
        #expect(!StarlinkSession(cookies: ["otra": "1"]).isComplete)

        let dead = network { _, _ in Self.json("", status: 403) }
        // Con el número se sabe por qué no la ha querido.
        await #expect(throws: ServiceError.http(403)) {
            try await StarlinkService(http: dead, secrets: secrets).signIn(with: session)
        }
        #expect(self.session(in: secrets) == nil)

        try await StarlinkService(http: network(), secrets: secrets).signIn(with: session)
        let saved = try #require(self.session(in: secrets))
        #expect(saved.cookies == ["Starlink.Com.Sso": "larga", "Starlink.Com.Access.V1": "nuevo1"])
        #expect(saved.email == "ana@ejemplo.com")
    }

    @Test func theAccountKnowsItsDishesAndItsPlan() async throws {
        let service = StarlinkService(http: network(), secrets: secrets())
        #expect(try await service.dishes() == [
            StarlinkListing(dishID: Self.dishID, routerID: "Router-0100000000000000000000B2", name: "Casa")
        ])
        // Sin saber cuál es, contesta la de la cuenta.
        #expect(try await service.reading(of: nil, via: .remote).dishID == Self.dishID)

        let plan = try await service.plan(of: dish)
        #expect(plan.name == "Residencial")
        #expect(plan.usage == 412.25)
        #expect(plan.allowance == nil, "100.000 GB es la forma que tiene Starlink de decir «ilimitado»")
        #expect(plan.start == (try Date("2026-12-09T00:00:00Z", strategy: .iso8601)))
        #expect(plan.end == (try Date("2027-01-09T00:00:00Z", strategy: .iso8601)))

        let withoutUsage = network { request, _ in
            request.url.path().contains("data-usage") ? Self.json("", status: 403) : nil
        }
        let onlyName = try await StarlinkService(http: withoutUsage, secrets: secrets()).plan(of: dish)
        #expect(onlyName == StarlinkPlan(name: "Residencial"))
    }

    @Test func anAccountWithoutDishesSaysSo() async {
        let empty = network { request, _ in
            request.url.path().contains("service-lines") ? Self.json(#"{"content": {"results": []}}"#) : nil
        }
        await #expect(throws: StarlinkError.noDishes) {
            try await StarlinkService(http: empty, secrets: secrets()).reading(of: nil, via: .remote)
        }
        // Que no haya lista no quiere decir que no haya antenas: Starlink ha cambiado algo.
        let changed = network { request, _ in
            request.url.path().contains("service-lines") ? Self.json(#"{"content": {}}"#) : nil
        }
        await #expect(throws: ServiceError.unexpectedFormat) {
            try await StarlinkService(http: changed, secrets: secrets()).dishes()
        }
    }
}
