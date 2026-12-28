import Foundation
import Testing
@testable import Dock

/// Respuestas inventadas, pero escritas con el esquema que dan la antena y el router: mismos números y mismos tipos.
enum StarlinkAnswers {
    static let status = envelope("""
        AAAAAYsYKqJ9hQMKSwocdXQwMTIzNDU2Ny04OWFiY2RlZi0wMTIzNDU2NxIRbWluaTFfcGFuZGFfcHJvZDEaEjIwMjYuMTIuMDku
        bXI5MDIxMCICRVNABxIECNjcBd0+CtcjPOI+Dw3NzEw8JQBAnEU9AADAf+o+BUgBkAEB/T4Ed+1MhT+APvpKjT8AANxBnT8AAEjB
        pT8AAIxCuj8ECAEQEcA/ZNA/Ado/AjAB4D8B6D8C8D8BgEABkkAHCAIVZmbmPppAGR0AAKBBJQAASMEtAACMQkUAAEjBTQAAmEK4
        QP///////////wGCQR9Sb3V0ZXItMDEwMDAwMDAwMDAwMDAwMDAwMDAwMEIygkEfUm91dGVyLTAxMDAwMDAwMDAwMDAwMDAwMDAw
        MDBBMaBBAahBAtJBJQofUm91dGVyLTAxMDAwMDAwMDAwMDAwMDAwMDAwMDBBMRICCAHSQSUKH1JvdXRlci0wMTAwMDAwMDAwMDAw
        MDAwMDAwMDAwQjISAggCgn0HCAJIA8g+AYAAAAAPZ3JwYy1zdGF0dXM6MA0K
        """)

    static let down = envelope("""
        AAAAAFWifVIKKgocdXQwMTIzNDU2Ny04OWFiY2RlZi0wMTIzNDU2NxIKcmV2NF9wcm9kM90+AACAP+o+A7gBAbI/FAgGEICIz9ic
        w73JFBiAurvILiABgEAHgAAAAA9ncnBjLXN0YXR1czowDQo=
        """)

    static let history = envelope("""
        AAAAAOOyfd8BCAfKPhQAAAAAAACAPwAAAAAAAAAAAAAAP9I+FAAAyEEAAIC/AACwQQAAuEEAAMBB2j4UgJaYSgAbt0oAJPRJABs3
        SgAkdEriPhQAJPRIAHwSSQBQQ0gAfJJIAFDDSIo/EggIEIDo3ZXrjr3JFBiA0pOtA5I/FAAASEIAAHBCAACgQQAA8EEAACBCmj9S
        ChQIARAJGICA8ZqkmN/6GCCA0pOtAwoQCAMQKxiA4Jax36nf+hggAQoUCAEQBxiAwLzHmrvf+hgggNCs8w4QgIDT1f+u1foYGICA
        iPSQ3t/6GIAAAAAPZ3JwYy1zdGF0dXM6MA0K
        """)

    static let short = envelope("""
        AAAAAGeyfWQIAso+EAAAAAAAAAAAAAAAAAAAAADSPhAAAKhBAACwQQAAAAAAAAAA2j4QACR0SQAk9EkAAAAAAAAAAOI+EABQw0cA
        UENIAAAAAAAAAACKPxMIARCA6N2V6469yRQYgPjnx40BgAAAAA9ncnBjLXN0YXR1czowDQo=
        """)

    static let sky = envelope("""
        AAAAADTCfTEIAxADGiQAAIC/AACAPwAAgL8AAAAAAACAPwAAAD8AAIC/AACAPgAAgL8tAACgQjACgAAAAA9ncnBjLXN0YXR1czow
        DQo=
        """)

    static let clients = envelope("""
        AAAAAVjSuwHTAgpECgVtYWxsYRIRNzQ6MjQ6OUY6MDA6MDA6MDIlAABYwkgDcAJ6H1JvdXRlci0wMTAwMDAwMDAwMDAwMDAwMDAw
        MDAwQjIKPgoGcm91dGVyEhE3NDoyNDo5RjowMDowMDowMXADeh9Sb3V0ZXItMDEwMDAwMDAwMDAwMDAwMDAwMDAwMEExClgKBHRl
        bGUSETYwOjc0OkY0OlhYOlhYOlhYJQAAQMIqCQjoB5UBAADEQTIFbQAAAD9IA2oRNzQ6MjQ6OUY6MDA6MDA6MDJwAfoBC1RlbGUg
        U2Fsw7Nu2AILCkQKB2xhbXBhcmESETYwOjc0OkY0OlhYOlhYOlhYJQAAjsIqBpUBAADAf0gCahE3NDoyNDo5RjowMDowMDowMtAC
        AdgCDAorEhEwMDoxMToyMjozMzo0NDo1NUgBahE3NDoyNDo5RjowMDowMDowMdgCDYAAAAAPZ3JwYy1zdGF0dXM6MA0K
        """)

    static let wifi = envelope("""
        AAAAAOGKvAHcAQrZARoCRVOKAiUKH1JvdXRlci0wMTAwMDAwMDAwMDAwMDAwMDAwMDAwQzMSAhgCigIuCh9Sb3V0ZXItMDEwMDAw
        MDAwMDAwMDAwMDAwMDAwMEIyEgsKB1Bhc2lsbG8YAuJEEvo+DOo+CUludml0YWRvc4g/AeJEZNo+DjE5Mi4xNjguMS4xLzI0+j4Q
        6j4HQW50aWd1YZg/Aqg/Afo+C+o+BUhvZ2FymD8C+j4T6j4NSG9nYXIgcsOhcGlkb5g/Bfo+E+o+DUhvZ2FyIHLDoXBpZG+YPwaa
        PwNsYW6AAAAAD2dycGMtc3RhdHVzOjANCg==
        """)

    private static func envelope(_ text: String) -> HTTPResponse {
        HTTPResponse(data: Data(base64Encoded: text, options: .ignoreUnknownCharacters) ?? Data(), status: 200)
    }
}

struct StarlinkMessageTests {
    private func date(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

    // MARK: Estado

    @Test func statusSaysHowTheDishIs() throws {
        let answer = try StarlinkQuestion.status.answer(in: StarlinkAnswers.status)
        #expect(answer.message(1)?.text(1) == "ut01234567-89abcdef-01234567")
        #expect(StarlinkStatus.router(in: answer) == "Router-0100000000000000000000A1")

        let status = StarlinkStatus(answer)
        #expect(status.hardware == "mini1_panda_prod1")
        #expect(status.software == "2026.12.09.mr90210")
        #expect(status.uptime == 93_784)
        #expect(status.outage == nil)
        #expect(status.suspension == nil)
        #expect(status.latency == 27.5)
        #expect(abs((status.loss ?? 0) - 0.01) < 0.0001)
        #expect(status.download == 124_500_000)
        #expect(status.upload == 8_200_000)
        #expect(abs((status.obstruction ?? 0) - 0.0125) < 0.0001)
        #expect(status.signal == .weak)
        #expect(status.satellites == 17)
        #expect(status.cableSpeed == 100)
        #expect(status.heading == -12.5)
        #expect(abs((status.misalignment ?? 0) - 6) < 0.001)
        #expect(status.update?.phase == .fetching)
        #expect(abs((status.update?.progress ?? 0) - 0.45) < 0.0001)
        #expect(status.update?.rebootHour == 3)
        #expect(status.snowMelt == .off)
        #expect(status.isThrottled == true)
        #expect(status.alerts == [.heating, .cableAt100])
    }

    @Test func statusSaysWhyThereIsNoInternet() throws {
        let status = StarlinkStatus(try StarlinkQuestion.status.answer(in: StarlinkAnswers.down))
        #expect(status.outage?.cause == .obstructed)
        #expect(status.outage?.start == (try date("2026-12-28T18:30:00Z")))
        #expect(status.outage?.duration == 12.5)
        #expect(status.suspension == 7)
        #expect(status.suspensionMessage?.contains("datos") == true)
        #expect(status.latency == nil)
        #expect(status.signal == .missing)
        #expect(status.loss == 1)
        #expect(status.alerts == [.noCable])
        // Lo que no ha dicho no se inventa.
        #expect(status.uptime == nil)
        #expect(status.misalignment == nil)
        #expect(status.snowMelt == nil)
    }

    @Test(arguments: [
        ("rev4_panda_prod2", StarlinkModel.standard), ("rev5_pez_prod1", .standard), ("mini1_panda_prod1", .mini),
        ("rev3_proto2", .motorized), ("rev2_proto4", .motorized), ("rev1_production", .motorized),
        ("rev4_hp_prod1", .performance), ("rev_hp1_proto0", .performance), ("otra", .unknown), (nil, .unknown)
    ] as [(String?, StarlinkModel)])
    func hardwareCodeTellsTheModel(code: String?, model: StarlinkModel) {
        #expect(StarlinkModel(hardware: code) == model)
    }

    // MARK: Historial

    /// La antena guarda los segundos en una rueda: el más antiguo no es el primero.
    @Test func historyIsUnrolledFromTheOldestSecond() throws {
        let history = StarlinkHistory(try StarlinkQuestion.history.answer(in: StarlinkAnswers.history))
        #expect(history.samples.map(\.age) == [4, 3, 2, 1, 0])
        #expect(history.samples.map(\.download) == [2e6, 3e6, 4e6, 5e6, 6e6])
        #expect(history.samples.map(\.upload) == [2e5, 3e5, 4e5, 5e5, 6e5])
        #expect(history.samples.map(\.power) == [20, 30, 40, 50, 60])
        // El último segundo se perdió entero, así que no tiene latencia.
        #expect(history.samples.map(\.latency) == [22, 23, 24, 25, nil])
        #expect(history.samples.map(\.loss) == [0, 0, 0.5, 0, 1])

        #expect(history.average.download == 4e6)
        #expect(history.average.latency == 23.5)
        #expect(history.average.loss == 0.3)
        #expect(history.averages(every: 2).map(\.age) == [4, 2, 0])
        #expect(history.averages(every: 2).map(\.download) == [2e6, 3.5e6, 5.5e6])
    }

    /// En el registro también hay cosas que no son cortes, como un móvil que cambia de banda.
    @Test func outagesComeFromTheLog() throws {
        let history = StarlinkHistory(try StarlinkQuestion.history.answer(in: StarlinkAnswers.history))
        #expect(history.outages.map(\.cause) == [.obstructed, .noInternet])
        #expect(history.outages.map(\.duration) == [4, 0.9])
        #expect(history.outages.first?.start == (try date("2026-12-28T18:20:00Z")))
        #expect(history.outagesSince == (try date("2026-12-28T06:00:00Z")))
    }

    /// Recién encendida, la rueda no ha dado ni una vuelta y puede que no haya registro.
    @Test func aDishThatHasJustStartedHasAShortHistory() throws {
        let history = StarlinkHistory(try StarlinkQuestion.history.answer(in: StarlinkAnswers.short))
        #expect(history.samples.map(\.download) == [1e6, 2e6])
        #expect(history.samples.map(\.age) == [1, 0])
        #expect(history.outages.map(\.cause) == [.booting])
        #expect(history.outages.first?.start == (try date("2026-12-28T18:00:00Z")))
        #expect(history.outagesSince == nil)
        #expect(StarlinkHistory().average == StarlinkHistory.Sample())
    }

    // MARK: Cielo

    /// Visto desde el norte: arriba está el norte y a la derecha, el este.
    @Test func skyMapFromTheNorth() {
        let map = StarlinkSkyMap(size: 3, cells: [-1, 1, -1, 0, 1, 0.5, -1, 0.25, -1])
        #expect(map.clarity(east: 0, north: 0) == 1)
        #expect(map.clarity(east: 0, north: 1) == 1)
        #expect(map.clarity(east: 0, north: -1) == 0.25)
        #expect(map.clarity(east: 1, north: 0) == 0.5)
        #expect(map.clarity(east: -1, north: 0) == 0)
        #expect(map.clarity(east: 0.8, north: 0.8) == nil, "Fuera del círculo")
        #expect(map.clarity(east: 0.7, north: 0.7) == nil, "Todavía no ha mirado ahí")
    }

    /// Visto desde la antena, lo que tiene delante está abajo, así que depende de hacia dónde mire.
    @Test(arguments: [
        (0.0, (north: 0.25, south: 1.0, east: 0.5, west: 0.0)),
        (90, (north: 0, south: 0.5, east: 0.25, west: 1)),
        (180, (north: 1, south: 0.25, east: 0, west: 0.5)),
        (-90, (north: 0.5, south: 0, east: 1, west: 0.25))
    ])
    func skyMapFromTheDish(heading: Double, sky: (north: Double, south: Double, east: Double, west: Double)) throws {
        let answer = try StarlinkQuestion.skyMap.answer(in: StarlinkAnswers.sky)
        let map = try #require(StarlinkSkyMap(answer, heading: heading))
        #expect(map.clarity(east: 0, north: 1) == sky.north)
        #expect(map.clarity(east: 0, north: -1) == sky.south)
        #expect(map.clarity(east: 1, north: 0) == sky.east)
        #expect(map.clarity(east: -1, north: 0) == sky.west)
    }

    /// La Mini lo manda visto desde ella aunque no lo diga; las fijas, con el norte arriba.
    @Test func aMapThatDoesNotSayHowItIsSeen() throws {
        let cells = [Float](arrayLiteral: -1, 1, -1, 0, 1, 0.5, -1, 0.25, -1)
        let packed = cells.flatMap { withUnsafeBytes(of: $0.bitPattern.littleEndian, Array.init) }
        let answer = try ProtobufMessage([0x08, 3, 0x10, 3] + ProtobufMessage.field(3, packed))
        #expect(StarlinkSkyMap(answer, heading: 0, isPortable: true)?.clarity(east: 0, north: 1) == 0.25)
        #expect(StarlinkSkyMap(answer, heading: 0)?.clarity(east: 0, north: 1) == 1)
        // Y uno a medias no se enseña.
        #expect(StarlinkSkyMap(try ProtobufMessage([0x08, 4, 0x10, 4] + ProtobufMessage.field(3, packed)), heading: 0) == nil)
    }

    // MARK: Wifi

    @Test func wifiHasItsRoutersAndItsDevices() throws {
        let wifi = StarlinkWifi(
            clients: try StarlinkQuestion.clients.answer(in: StarlinkAnswers.clients),
            config: try StarlinkQuestion.wifi.answer(in: StarlinkAnswers.wifi)
        )
        // Cada banda con su nombre. Ni la red de invitados ni una que está apagada.
        #expect(wifi.networks == [
            StarlinkNetwork(name: "Hogar", links: [.band2]),
            StarlinkNetwork(name: "Hogar rápido", links: [.band5, .band5High])
        ])
        // Primero el principal y, al final, el que está emparejado pero no contesta.
        #expect(wifi.routers.map(\.name) == ["Router principal", "Pasillo", "Router mesh"])
        #expect(wifi.routers.map(\.isMain) == [true, false, false])
        #expect(wifi.routers.map(\.isMissing) == [false, false, true])
        #expect(wifi.routers.map(\.signal) == [nil, -54, nil])

        let clients = wifi.clients
        // Los routers no son aparatos. Primero, el que más usa la conexión.
        #expect(clients.map(\.name) == ["Tele Salón", "lampara", "Sin nombre"])
        #expect(clients.map(\.link) == [.band5, .band2, .cable])
        #expect(clients.map(\.signal) == [-48, -71, nil])
        #expect(clients.map(\.download) == [24_500_000, 0, 0])
        #expect(clients.map(\.upload) == [500_000, 0, 0])
        #expect(clients.map(\.isPaused) == [false, true, false])
        // Dos de la misma marca pueden traer la misma dirección.
        #expect(Set(clients.map(\.id)).count == 3)

        #expect(clients.map { wifi.network(of: $0)?.name } == ["Hogar rápido", "Hogar", nil])
        #expect(wifi.networks.map(wifi.clients(in:)) == [1, 1])
        #expect(clients.map { wifi.router(of: $0)?.name } == ["Pasillo", "Pasillo", "Router principal"])
        #expect(wifi.routers.map(wifi.clients(of:)) == [1, 2, 0])
    }

    /// Con un solo router, todo cuelga de él y no hace falta decirlo en cada aparato.
    @Test func oneRouterNeedsNoExplanation() throws {
        var wifi = StarlinkWifi(clients: try StarlinkQuestion.clients.answer(in: StarlinkAnswers.clients), config: nil)
        #expect(wifi.networks.isEmpty)
        #expect(wifi.routers.map(\.name) == ["Router principal", "Router mesh"])
        wifi.routers.removeLast()
        // Tampoco la red, si todas las bandas se llaman igual.
        wifi.networks = [StarlinkNetwork(name: "Hogar", links: [.band2, .band5])]
        #expect(wifi.clients.allSatisfy { wifi.router(of: $0) == nil && wifi.network(of: $0) == nil })
        #expect(wifi.clients(of: wifi.routers[0]) == 3)
    }

    // MARK: Preguntas y errores

    /// Comparado con lo que escribe el esquema oficial para las mismas preguntas.
    @Test(arguments: [
        (StarlinkQuestion.status, nil, "e23e00"), (.history, "ut01", "6a0475743031fa3e00"), (.skyMap, nil, "c27d00"),
        (.clients, "Router-01", "6a09526f757465722d3031d2bb0100"), (.wifi, nil, "8abc0100")
    ] as [(StarlinkQuestion, String?, String)])
    func questionsAreWrittenLikeTheOfficialSchema(question: StarlinkQuestion, device: String?, expected: String) throws {
        let message = question.message(to: device)
        #expect(message.map { String(format: "%02x", $0) }.joined() == expected)

        let url = try #require(URL(string: "http://192.168.100.1:9201/"))
        let request = GRPCWeb.request(message, to: url)
        #expect(request.method == "POST")
        #expect(request.headers["Content-Type"] == "application/grpc-web+proto")
        #expect(request.body == Data([0, 0, 0, 0, UInt8(message.count)] + message))
    }

    @Test func refusalsAreRead() {
        // Sin nada que contar, el resultado va en las cabeceras.
        let inHeaders = HTTPResponse(
            data: Data(), status: 200, headers: ["grpc-status": "5", "grpc-message": "DEVICE_NOT_CONNECTED"]
        )
        #expect(throws: GRPCError(code: 5, message: "DEVICE_NOT_CONNECTED")) {
            try StarlinkQuestion.status.answer(in: inHeaders)
        }
        let trailer = Array("grpc-status: 7\r\ngrpc-message: not%20allowed\r\n".utf8)
        let inTheBody = HTTPResponse(data: Data([0x80, 0, 0, 0, UInt8(trailer.count)] + trailer), status: 200)
        #expect(throws: GRPCError(code: 7, message: "not allowed")) { try StarlinkQuestion.status.answer(in: inTheBody) }
        #expect(throws: ServiceError.http(502)) {
            try StarlinkQuestion.status.answer(in: HTTPResponse(data: Data(), status: 502))
        }
    }

    /// Una respuesta cortada, vacía o de otra pregunta no puede cerrar la app ni pasar por buena.
    @Test func brokenAnswersAreNotUnderstood() {
        let whole = StarlinkAnswers.status.data
        for size in [0, 3, 5, 40, whole.count / 2] {
            #expect(throws: ServiceError.unexpectedFormat, "Con \(size) bytes") {
                try StarlinkQuestion.status.answer(in: HTTPResponse(data: whole.prefix(size), status: 200))
            }
        }
        #expect(throws: ServiceError.unexpectedFormat) { try StarlinkQuestion.history.answer(in: StarlinkAnswers.status) }
        for bytes: [UInt8] in [[0x80], [0x0A, 0x05, 0x01], [0x0D, 0x01], [0x07], Array(repeating: 0xFF, count: 12)] {
            #expect(throws: ProtobufMessage.Malformed.self) { try ProtobufMessage(bytes) }
        }
    }

    @Test func aRefusalInsideTheAnswerIsAlsoARefusal() {
        // Campo 2: el resultado, con su código (1) y su explicación (2).
        let message = ProtobufMessage.field(2, [0x08, 0x07] + ProtobufMessage.field(2, "no".utf8))
        let response = HTTPResponse(data: Data([0, 0, 0, 0, UInt8(message.count)] + message), status: 200)
        #expect(throws: GRPCError(code: 7, message: "no")) { try StarlinkQuestion.status.answer(in: response) }
    }

    @Test func everyCauseAndAlertIsExplained() {
        for alert in StarlinkAlert.allCases { #expect(alert.message.hasSuffix(".")) }
        for code in 0...14 {
            guard let cause = StarlinkOutage.Cause(rawValue: code) else { continue }
            #expect(!cause.title.isEmpty)
            #expect(cause.explanation.last.map { ".…".contains($0) } == true)
        }
        for code in 2...20 {
            var status = StarlinkStatus()
            status.suspension = code
            #expect(status.suspensionMessage?.hasSuffix(".") == true)
        }
    }
}
