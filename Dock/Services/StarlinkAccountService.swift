import Foundation

/// Cuenta de Starlink, con la sesión que abre el usuario en starlink.com.
///
/// Starlink no tiene un acceso oficial para los clientes particulares. Las direcciones salen de los proyectos abiertos
/// starlink-client (https://github.com/Eitol/starlink-client) y Dishylink (https://github.com/DaveyHert/Dishylink), y
/// pueden cambiar sin avisar. Dock se presenta con su nombre: no se hace pasar por la app oficial ni por un navegador.
actor StarlinkAccountService {
    /// Lo último que una antena ha contado a Starlink.
    struct Report: Sendable {
        let date: Date
        let status: StarlinkStatus
    }

    private let http: any HTTPClient
    private let secrets: any SecretStoring
    /// Renovación del pase en marcha: si hacen falta dos a la vez, se comparte.
    private var renewal: Task<StarlinkSession, any Error>?
    private var lastRenewal = Date.distantPast
    /// Contratos de la cuenta. No cambian de un minuto a otro.
    private var lines: (list: [JSONValue], readAt: Date)?

    /// La sesión dura semanas, pero el pase que va con cada petición, solo unos minutos.
    private static let passLifetime: TimeInterval = 5 * 60

    init(http: any HTTPClient, secrets: any SecretStoring) {
        self.http = http
        self.secrets = secrets
    }

    // MARK: - Cuenta

    func dishes() async throws -> [StarlinkListing] {
        try await contracts(isFresh: true).flatMap { line in
            (line["userTerminals"]?.list ?? []).compactMap { dish in
                Self.dishID(of: dish).map { id in
                    StarlinkListing(
                        dishID: id, routerID: Self.routerIDs(of: dish).first,
                        name: [dish["nickname"], line["nickname"]].compactMap { $0?.text }.first { !$0.isEmpty }
                    )
                }
            }
        }
    }

    func plan(of dishID: String) async throws -> StarlinkPlan {
        let line = try await contract(of: dishID)
        var usage: JSONValue?
        if let account = line["accountReferenceId"]?.text, let number = line["serviceLineNumber"]?.text {
            // Sin los datos gastados, el nombre del plan sigue valiendo.
            usage = try? await json("telemetryagg/v1/data-usage/account/\(account)/service-line/\(number)/annotated")
        }
        return StarlinkPlan(line: line, usage: usage)
    }

    func lastReport(of dishID: String) async throws -> Report? {
        guard let account = try await contract(of: dishID)["accountReferenceId"] else { return nil }
        return Self.report(of: dishID, in: try await json("device-data/cache/v1/telemetry", ["accountNumber": account]))
    }

    /// Todos los routers que cuelgan de una antena, sin decir cuál es el principal.
    func routers(of dishID: String) async throws -> [String] {
        let dishes = try await contract(of: dishID)["userTerminals"]?.list ?? []
        return dishes.first { Self.dishID(of: $0) == dishID }.map(Self.routerIDs) ?? []
    }

    // La cuenta da los identificadores sin el principio con el que los aparatos se nombran a sí mismos.

    private static func dishID(of dish: JSONValue) -> String? {
        dish["userTerminalId"]?.text.map { $0.hasPrefix("ut") ? $0 : "ut\($0)" }
    }

    private static func routerIDs(of dish: JSONValue) -> [String] {
        (dish["routers"]?.list ?? []).compactMap { router in
            router["routerId"]?.text.map { $0.hasPrefix("Router-") ? $0 : "Router-\($0)" }
        }
    }

    private func contract(of dishID: String) async throws -> JSONValue {
        let lines = try await contracts()
        let line = lines.first { line in
            line["userTerminals"]?.list?.contains { Self.dishID(of: $0) == dishID } == true
        }
        guard let line else { throw StarlinkError.noDishes }
        return line
    }

    private func contracts(isFresh: Bool = false) async throws -> [JSONValue] {
        if !isFresh, let lines, lines.readAt.timeIntervalSinceNow > -10 * 60 { return lines.list }
        let answer = try await json(
            "webagg/v2/accounts/service-lines?limit=100&page=0&isConverting=false&onlyActive=false&onlyNoUts=false"
        )
        guard let list = answer["content"]?["results"]?.list else { throw ServiceError.unexpectedFormat }
        lines = (list, .now)
        return list
    }

    /// Los partes llegan como una tabla: por un lado, el nombre de las columnas de cada tipo de aparato y, por otro,
    /// las filas.
    static func report(of dishID: String, in answer: JSONValue) -> Report? {
        let columns = answer["data"]?["columnNamesByDeviceType"]?["u"]?.list?.compactMap(\.text) ?? []
        let reports = (answer["data"]?["values"]?.list ?? []).compactMap { row -> Report? in
            guard let row = row.list, row.first?.text == "u" else { return nil }
            let values = Dictionary(zip(columns, row)) { first, _ in first }
            guard values["DeviceId"]?.text == dishID, let time = values["UtcTimestampNs"]?.number else { return nil }
            var status = StarlinkStatus()
            status.software = values["RunningSoftwareVersion"]?.text
            status.uptime = values["Uptime"]?.integer
            status.latency = values["PingLatencyMsAvg"]?.number
            status.loss = values["PingDropRateAvg"]?.number
            // Aquí vienen en megabits.
            status.download = values["DownlinkThroughput"]?.number.map { $0 * 1e6 }
            status.upload = values["UplinkThroughput"]?.number.map { $0 * 1e6 }
            status.obstruction = values["ObstructionPercentTime"]?.number.map { $0 / 100 }
            return Report(date: Date(timeIntervalSince1970: time / 1e9), status: status)
        }
        return reports.max { $0.date < $1.date }
    }

    // MARK: - Sesión

    func signIn(with session: StarlinkSession) async throws {
        try save(await authenticated(session))
        lines = nil
    }

    private var stored: StarlinkSession? { StarlinkSession(secret: secrets.read(StarlinkSession.secretName)) }

    private func save(_ session: StarlinkSession) throws {
        try secrets.save(session.secret, as: StarlinkSession.secretName)
        lastRenewal = .now
    }

    /// Consigue otro pase con la misma sesión.
    private func renewed(_ session: StarlinkSession) async throws -> StarlinkSession {
        if let renewal { return try await renewal.value }
        let task = Task {
            let renewed: StarlinkSession
            do {
                renewed = try await authenticated(session)
            } catch ServiceError.http(let status) where status == 401 || status == 403 {
                throw StarlinkError.expiredSession
            }
            // Se puede haber cerrado la sesión mientras tanto.
            guard stored != nil else { throw StarlinkError.signedOut }
            try save(renewed)
            return renewed
        }
        renewal = task
        defer { renewal = nil }
        return try await task.value
    }

    /// Pregunta a Starlink de quién es la sesión. Con la respuesta llega el pase nuevo.
    private func authenticated(_ session: StarlinkSession) async throws -> StarlinkSession {
        guard let url = URL(string: "https://api.starlink.com/auth-rp/auth/user") else {
            throw ServiceError.connectionFailed
        }
        let response = try await http.response(to: HTTPRequest(
            url: url, headers: ["Accept": "application/json", "Cookie": session.header]
        ))
        guard 200..<300 ~= response.status else { throw ServiceError.http(response.status) }
        var session = session
        for (name, value) in response.cookies { session.cookies[name] = value }
        let user = try? JSONDecoder().decode(JSONValue.self, from: response.data)
        session.email = user?["email"]?.text ?? session.email
        return session
    }

    // MARK: - Peticiones

    /// Pregunta a la antena o al router a través de la red de Starlink.
    func ask(_ question: StarlinkQuestion, to device: String) async throws -> ProtobufMessage {
        let request = GRPCWeb.request(question.message(to: device), to: try Self.url("SpaceX.API.Device.Device/Handle"))
        return try question.answer(in: await authorized(request))
    }

    private func json(_ path: String, _ parameters: [String: JSONValue]? = nil) async throws -> JSONValue {
        var request = HTTPRequest(url: try Self.url(path), headers: ["Accept": "application/json"])
        if let parameters {
            request.method = "POST"
            request.headers["Content-Type"] = "application/json"
            request.body = Data(JSONValue.object(parameters).json.utf8)
        }
        let response = try await authorized(request)
        guard 200..<300 ~= response.status else { throw ServiceError.http(response.status) }
        guard let answer = try? JSONDecoder().decode(JSONValue.self, from: response.data), answer.object != nil else {
            throw ServiceError.unexpectedFormat
        }
        return answer
    }

    private static func url(_ path: String) throws -> URL {
        guard let url = URL(string: "https://starlink.com/api/\(path)") else { throw ServiceError.connectionFailed }
        return url
    }

    /// Hace una petición con el pase al día. Si Starlink lo da por caducado antes de tiempo, la repite con otro.
    private func authorized(_ request: HTTPRequest) async throws -> HTTPResponse {
        guard var session = stored else { throw StarlinkError.signedOut }
        if lastRenewal.timeIntervalSinceNow < -Self.passLifetime { session = try await renewed(session) }

        var request = request
        request.headers["Cookie"] = session.header
        let response = try await http.response(to: request)
        guard Self.isUnauthorized(response) || response.status == 403 else { return response }

        request.headers["Cookie"] = try await renewed(session).header
        let secondResponse = try await http.response(to: request)
        guard !Self.isUnauthorized(secondResponse) else { throw StarlinkError.expiredSession }
        return secondResponse
    }

    private static func isUnauthorized(_ response: HTTPResponse) -> Bool {
        response.status == 401 || response.headers["grpc-status"] == "16"
    }
}
