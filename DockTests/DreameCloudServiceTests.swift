import Foundation
import Testing
@testable import Dock

struct DreameCloudServiceTests {
    private static let list = #"""
    {"code": 0, "success": true, "msg": "操作成功", "data": {"page": {"records": [
        {"did": "790160690", "model": "dreame.vacuum.r2492a", "customName": "Conga", "online": true, "battery": 71,
         "latestStatus": 6, "bindDomain": "10000.mt.eu.iot.dreame.tech:19973", "deviceInfo": {"displayName": "L40 Ultra"}},
        {"did": 790160691, "model": "dreame.vacuum.p2009", "customName": "", "online": false,
         "bindDomain": "20000.mt.eu.iot.dreame.tech:19973", "deviceInfo": {"displayName": "Dreame D9"}},
        {"did": "790160692", "model": "dreame.hold.w2422", "customName": "Fregona", "online": true},
        {"model": "dreame.vacuum.sin-identificador"}
    ], "total": "4"}}}
    """#
    private static let properties = #"""
    {"code": 0, "success": true, "data": [
        {"key": "2.1", "value": "13", "updateDate": 1798400000000}, {"key": "2.2", "value": "0"},
        {"key": "3.1", "value": "100"}, {"key": "3.2", "value": 3}, {"key": "4.2", "value": "38"},
        {"key": "4.3", "value": "42"}, {"key": "4.1"}
    ]}
    """#
    private static let token = #"""
    {"access_token": "nueva", "refresh_token": "otra", "expires_in": 7200, "uid": "1", "tenant_id": "000000", "region": "eu"}
    """#

    private func secrets(expiresIn: TimeInterval = 3600) -> MemorySecrets {
        let secrets = MemorySecrets()
        let session = DreameSession(
            email: "ana@ejemplo.com", region: .eu, accessToken: "vieja", refreshToken: "renovar",
            expiresAt: .now.addingTimeInterval(expiresIn)
        )
        secrets.save(session.secret, as: DreameSession.secretName)
        return secrets
    }

    private func session(in secrets: MemorySecrets) -> DreameSession? {
        DreameSession(secret: secrets.read(DreameSession.secretName))
    }

    private let robot = VacuumState(dreameID: "790160690", model: "dreame.vacuum.r2492a", route: "10000", isOnline: true)

    // MARK: Robots

    @Test func robotsComeWithTheirState() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [("listV2", Self.list), ("iotstatus/props", Self.properties)])
        let robots = try await DreameCloudService(http: http, secrets: secrets()).robots()

        #expect(robots.map(\.name) == ["Conga", "Dreame D9"])
        #expect(robots.map(\.modelName) == ["Dreame L40 Ultra", "Dreame D9"])
        #expect(robots.map(\.state.dreameID) == ["790160690", "790160691"])
        #expect(robots.map(\.state.route) == ["10000", "20000"])
        #expect(robots.map(\.state.isOnline) == [true, false])
        let state = robots[0].state
        #expect(state.activity == .docked)
        #expect(state.battery?.level == 100)
        #expect(state[.cleaningTime] == 38)
        #expect(state[.cleanedArea] == 42)
        #expect(state.lastOnline != nil)
        #expect(http.requests.allSatisfy { $0.url.host() == "eu.iot.dreame.tech" && $0.url.port == 13267 })
        #expect(http.requests.allSatisfy { $0.headers["Dreame-Auth"] == "vieja" })
    }

    /// Si no se puede leer el detalle, la lista ya dice la batería y qué está haciendo.
    @Test func theListIsEnoughWhenTheDetailFails() async throws {
        let http = StubHTTPClient(.failure(.timedOut), answers: [("listV2", Self.list)])
        let robots = try await DreameCloudService(http: http, secrets: secrets()).robots()
        #expect(robots[0].state.battery?.level == 71)
        #expect(robots[0].state.activity == .charging)
    }

    /// Que no haya lista no quiere decir que no haya robots: la nube ha cambiado.
    @Test func aDifferentAnswerIsNotAnEmptyAccount() async {
        let http = StubHTTPClient(#"{"code": 0, "data": {"devices": []}}"#)
        let service = DreameCloudService(http: http, secrets: secrets())
        await #expect(throws: DreameError.unknownAnswer(status: 200)) { try await service.robots() }
    }

    // MARK: Órdenes

    @Test(arguments: [(VacuumCommand.start, 2, 1), (.pause, 2, 2), (.dock, 3, 1), (.locate, 7, 1)])
    func commandsTravelAsRobotActions(command: VacuumCommand, service: Int, action: Int) async throws {
        let http = StubHTTPClient(#"{"code": 0, "data": {"id": 1, "result": {"code": 0}}}"#)
        try await DreameCloudService(http: http, secrets: secrets()).send(command, to: robot)

        let request = try #require(http.requests.first)
        #expect(request.method == "POST")
        #expect(request.url.path() == "/dreame-iot-com-10000/device/sendCommand")
        let body = try JSONDecoder().decode(JSONValue.self, from: #require(request.body))
        #expect(body["did"]?.text == "790160690")
        #expect(body["data"]?["method"]?.text == "action")
        #expect(body["data"]?["id"] == body["id"])
        #expect(body["data"]?["params"] == .object([
            "did": .text("790160690"), "siid": .number(Double(service)), "aiid": .number(Double(action)), "in": .list([])
        ]))
    }

    // MARK: Mapa

    /// Lo que se le pide al robot y lo que contesta: los datos del mapa, el nombre de un fichero o nada.
    private func mapAnswer(_ outputs: [Int: String]) throws -> String {
        let list = outputs.sorted { $0.key < $1.key }.map { JSONValue.object(["piid": .number(Double($0)), "value": .text($1)]) }
        return #"{"code": 0, "data": {"result": {"code": 0, "out": \#(JSONValue.list(list).json)}}}"#
    }

    private static let link = #"{"code": 0, "data": "https://ficheros.ejemplo.com/mapa?firma=1"}"#

    @Test func theMapIsAskedToTheRobot() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("sendCommand", try mapAnswer([1: "", 3: "ali/mapa.gz", 5: "1798900000000"])), ("getDownloadUrl", Self.link),
            ("ficheros.ejemplo.com", DemoData.vacuumMap)
        ])
        let map = try await DreameCloudService(http: http, secrets: secrets()).map(of: robot)
        #expect(map.rooms.count == 7)

        #expect(http.requestedURLs.map(\.lastPathComponent) == ["sendCommand", "getDownloadUrl", "mapa"])
        func body(_ index: Int) throws -> JSONValue {
            try JSONDecoder().decode(JSONValue.self, from: #require(http.requests[index].body))
        }
        let question = try body(0)["data"]?["params"]
        #expect(question?["siid"]?.integer == 6)
        #expect(question?["aiid"]?.integer == 1)
        #expect(question?["in"]?.list?.first?["piid"]?.integer == 2)
        #expect(question?["in"]?.list?.first?["value"]?["frame_type"]?.text == "I")
        #expect(try body(1) == .object([
            "did": .text("790160690"), "model": .text("dreame.vacuum.r2492a"), "filename": .text("ali/mapa.gz"), "region": .text("eu")
        ]))
        // A quien guarda los ficheros no se le enseña la sesión.
        #expect(http.requests[2].headers.isEmpty)
    }

    @Test func aSmallMapComesInTheAnswer() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [("sendCommand", try mapAnswer([1: DemoData.vacuumMap]))])
        #expect(try await DreameCloudService(http: http, secrets: secrets()).map(of: robot).rooms.count == 7)
        #expect(http.requests.count == 1)
    }

    /// Dormido o sin wifi, el robot no contesta, pero el último mapa sigue en la nube.
    @Test(arguments: [#""ali/mapa.gz""#, #""[\"ali/mapa.gz\"]""#, #"["ali/mapa.gz"]"#])
    func withoutTheRobotTheLastMapIsUsed(name: String) async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("sendCommand", #"{"code": 80001, "msg": "timeout"}"#), ("getDownloadUrl", Self.link),
            ("iotstatus/props", #"{"code": 0, "data": [{"key": "6.1"}, {"key": "6.3", "value": \#(name)}]}"#),
            ("ficheros.ejemplo.com", DemoData.vacuumMap)
        ])
        #expect(try await DreameCloudService(http: http, secrets: secrets()).map(of: robot).rooms.count == 7)
    }

    /// Algunos robots usan un solo campo: con un 0 delante va el mapa y con un 1, el nombre del fichero.
    @Test(arguments: [13: "0,\(DemoData.vacuumMap)", 14: "1,ali/mapa.gz"])
    func olderAnswersAreUnderstood(number: Int, value: String) async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("sendCommand", try mapAnswer([13: value])), ("getDownloadUrl", Self.link), ("ficheros.ejemplo.com", DemoData.vacuumMap)
        ])
        #expect(try await DreameCloudService(http: http, secrets: secrets()).map(of: robot).rooms.count == 7)
        #expect(http.requests.count == (number == 13 ? 1 : 3))
    }

    @Test func roomsCanComeFromTheListOfSavedMaps() async throws {
        let small = MapFile(rows: ["1111", "1111", "1111", "1111"], identifier: 3), house = MapFile(identifier: 7)
        let list = JSONValue.object([
            "curr_id": .number(7), "mapstr": .list(try [small, house].map { .object(["map": .text(try $0.text), "angle": .text("90")]) })
        ])
        let location = #"{\"object_name\":\"ali/lista.json\",\"md5\":\"x\"}"#
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("sendCommand", try mapAnswer([1: MapFile(rows: ["..", ".."]).text])), ("getDownloadUrl", Self.link),
            ("iotstatus/props", #"{"code": 0, "data": [{"key": "6.8", "value": "\#(location)"}]}"#),
            ("ficheros.ejemplo.com", list.json)
        ])
        let map = try await DreameCloudService(http: http, secrets: secrets()).map(of: robot)
        #expect(map.rooms.count == 2)
        #expect(map.height > map.width, "Girado, es más alto que ancho")
    }

    @Test func aFileThatCannotBeDownloadedSaysWhy() async throws {
        let http = StubHTTPClient(.failure(.http(403)), answers: [
            ("sendCommand", try mapAnswer([3: "ali/mapa.gz,clave"])), ("getDownloadUrl", Self.link)
        ])
        let service = DreameCloudService(http: http, secrets: secrets())
        await #expect(throws: DreameError.unreadableMap(reason: "no se puede bajar, el servidor ha respondido con un error (403)")) {
            try await service.map(of: robot)
        }
    }

    @Test(arguments: [
        ([5: "1798900000000"], DreameError.unreadableMap(reason: "el robot no lo ha mandado (5)")),
        ([1: "esto no es"], .unreadableMap(reason: "ha llegado algo que Dock no entiende (10)")),
        ([1: "\(DemoData.vacuumMap),clave"], .unreadableMap(reason: "está cifrado de una forma que Dock no conoce"))
    ] as [([Int: String], DreameError)])
    func aMapThatCannotBeReadIsExplained(outputs: [Int: String], error: DreameError) async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("sendCommand", try mapAnswer(outputs)), ("iotstatus/props", #"{"code": 0, "data": []}"#)
        ])
        let service = DreameCloudService(http: http, secrets: secrets())
        await #expect(throws: error) { try await service.map(of: robot) }
    }

    @Test(arguments: [
        (#"{"code": 80001, "success": false, "msg": "timeout"}"#, 200, DreameError.unconfirmed),
        (#"{"code": 80001, "msg": "timeout"}"#, 504, .unconfirmed),
        (#"{"code": 0, "success": true, "data": null}"#, 200, .unconfirmed),
        (#"{"code": 0, "data": {"result": {"code": -9999}}}"#, 200, .refused(code: -9999, message: "el robot no puede hacerlo ahora")),
        (#"{"code": 10001, "msg": "param error"}"#, 200, .refused(code: 10001, message: "param error")),
        ("<html>", 404, .unknownAnswer(status: 404)),
        ("", 429, .tooManyRequests)
    ])
    func failuresAreExplained(json: String, status: Int, error: DreameError) async {
        let service = DreameCloudService(http: StubHTTPClient(json, status: status), secrets: secrets())
        await #expect(throws: error) { try await service.send(.start, to: robot) }
    }

    // MARK: Sesión

    @Test func signingInKeepsTheSessionButNotThePassword() async throws {
        let http = StubHTTPClient(Self.token)
        let secrets = MemorySecrets()
        try await DreameCloudService(http: http, secrets: secrets).signIn(
            with: DreameCredentials(email: " ana+casa@ejemplo.com ", password: "contraseña", region: .eu)
        )

        let request = try #require(http.requests.first)
        #expect(request.url.absoluteString == "https://eu.iot.dreame.tech:13267/dreame-auth/oauth/token")
        #expect(request.headers["Content-Type"] == "application/x-www-form-urlencoded")
        #expect(request.headers["Dreame-Auth"] == nil)
        // Se presenta como Dock: no finge ser otra aplicación.
        #expect(request.headers["User-Agent"] == nil)
        let form = String(decoding: try #require(request.body), as: UTF8.self)
        #expect(form.contains("grant_type=password"))
        #expect(form.contains("username=ana%2Bcasa%40ejemplo.com"))
        #expect(!form.contains("contrase"))

        let saved = try #require(session(in: secrets))
        #expect(saved.email == "ana+casa@ejemplo.com")
        #expect(saved.accessToken == "nueva")
        #expect(saved.refreshToken == "otra")
        #expect(saved.expiresAt > .now.addingTimeInterval(7000))
        #expect(secrets.read(DreameSession.secretName)?.contains("contrase") == false)
    }

    /// Calculado aparte con `md5sum`.
    @Test func thePasswordTravelsAsTheFingerprintTheCloudExpects() {
        #expect(DreameCloudService.hash(ofPassword: "1234") == "1528de17f9339ac9d34e8fc73adbe4a1")
        #expect(DreameCloudService.hash(ofPassword: "contraseña") == "2e4e2467e58f8c0f36d5271ff3da90de")
    }

    @Test func wrongCredentialsAreNotSaved() async {
        let http = StubHTTPClient(#"{"error": "invalid_grant", "error_description": "Bad credentials"}"#, status: 400)
        let secrets = MemorySecrets()
        let service = DreameCloudService(http: http, secrets: secrets)
        await #expect(throws: DreameError.wrongCredentials(answer: "Bad credentials")) {
            try await service.signIn(with: DreameCredentials(email: "a", password: "b"))
        }
        #expect(session(in: secrets) == nil)
    }

    /// Un servidor saturado no dice nada de la contraseña.
    @Test func aBusyServerIsNotAWrongPassword() async {
        let service = DreameCloudService(http: StubHTTPClient("", status: 503), secrets: MemorySecrets())
        await #expect(throws: ServiceError.http(503)) { try await service.signIn(with: DreameCredentials()) }
    }

    @Test func anExpiredSessionIsRenewedOnce() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("oauth/token", Self.token), ("listV2", Self.list), ("iotstatus/props", Self.properties)
        ])
        let secrets = secrets(expiresIn: -60)
        let service = DreameCloudService(http: http, secrets: secrets)
        async let first = service.robots()
        async let second = service.robots()
        _ = try await (first, second)

        let renewals = http.requests.filter { $0.url.path().hasSuffix("oauth/token") }
        #expect(renewals.count == 1)
        #expect(renewals.first?.body.map { String(decoding: $0, as: UTF8.self) }?.contains("refresh_token=renovar") == true)
        #expect(session(in: secrets)?.accessToken == "nueva")
        #expect(http.requests.filter { $0.url.path().hasSuffix("listV2") }.allSatisfy { $0.headers["Dreame-Auth"] == "nueva" })
    }

    @Test func aSessionThatCannotBeRenewedAsksToSignInAgain() async {
        let http = StubHTTPClient(#"{"error_description": "Invalid refresh token"}"#, status: 400)
        let service = DreameCloudService(http: http, secrets: secrets(expiresIn: -60))
        await #expect(throws: DreameError.expiredSession) { try await service.robots() }
    }

    /// El rechazo también puede venir dentro de una respuesta correcta.
    @Test func afterRenewingTheRequestIsRepeatedOnlyOnce() async {
        let http = StubHTTPClient(.success(Data(#"{"code": 401}"#.utf8)), answers: [("oauth/token", Self.token)])
        let service = DreameCloudService(http: http, secrets: secrets())
        await #expect(throws: DreameError.expiredSession) { try await service.robots() }
        #expect(http.requestedURLs.map { $0.lastPathComponent } == ["listV2", "token", "listV2"])
    }

    /// Dreame puede dar por terminada una sesión que aún no había caducado, y no siempre lo dice igual.
    @Test(arguments: [#"{"code": 401}"#, #"{"code": 10007}"#, ""])
    func aRejectedSessionIsRenewed(json: String) async throws {
        let http = StubHTTPClient(json, status: 401)
        let service = DreameCloudService(http: http, secrets: secrets())
        await #expect(throws: DreameError.expiredSession) { try await service.robots() }
        #expect(http.requestedURLs.map { $0.lastPathComponent } == ["listV2", "token"])
    }

    @Test func nothingIsSentWithoutASession() async {
        let http = StubHTTPClient(Self.list)
        let service = DreameCloudService(http: http, secrets: MemorySecrets())
        await #expect(throws: DreameError.signedOut) { try await service.robots() }
        #expect(http.requests.isEmpty)
    }
}
