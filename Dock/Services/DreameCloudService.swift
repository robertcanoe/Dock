import CryptoKit
import Foundation

/// Nube de Dreame, la que usa la app de Dreamehome, con la cuenta del usuario.
///
/// Dreame no publica esta API. Las direcciones y los números salen del proyecto abierto dreame-vacuum
/// (https://github.com/Tasshack/dreame-vacuum) y Dreame puede cambiarlos sin avisar. Dock no se hace pasar
/// por la app oficial: se presenta con su nombre y solo usa el identificador que la nube pide a cualquiera.
actor DreameCloudService: VacuumServing {
    private let http: any HTTPClient
    private let secrets: any SecretStoring
    /// Renovación de la sesión en marcha: si hacen falta dos a la vez, se comparte.
    private var renewal: Task<DreameSession, any Error>?

    init(http: any HTTPClient, secrets: any SecretStoring) {
        self.http = http
        self.secrets = secrets
    }

    // MARK: - Robots

    func robots() async throws -> [VacuumListing] {
        let list = try await request("dreame-user-iot/iotuserbind/device/listV2", [
            // También los que otra persona ha compartido con esta cuenta.
            "sharedStatus": .number(1), "current": .number(1), "size": .number(100)
        ])
        let listings = try Self.listings(in: list)
        return await withTaskGroup(of: (Int, VacuumListing).self) { group in
            for (index, listing) in listings.enumerated() {
                group.addTask {
                    // Si falla, vale lo que ya dice la lista: la batería y qué está haciendo.
                    let values = (try? await self.values(of: listing.state)) ?? [:]
                    var listing = listing
                    listing.state.values.merge(values) { _, new in new }
                    return (index, listing)
                }
            }
            var result: [(Int, VacuumListing)] = []
            for await listing in group { result.append(listing) }
            return result.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    /// Lo último que el robot le ha contado a la nube. No lo despierta ni depende de que conteste.
    private func values(of robot: VacuumState) async throws -> [String: Int] {
        let keys = VacuumState.Property.allCases.map(\.rawValue).joined(separator: ",")
        let answer = try await request("dreame-user-iot/iotstatus/props", [
            "did": .text(robot.dreameID), "keys": .text(keys)
        ])
        return Self.values(in: answer)
    }

    func send(_ command: VacuumCommand, to robot: VacuumState) async throws {
        let route = robot.route.isEmpty ? "" : "-\(robot.route)"
        let answer = try await request(
            "dreame-iot-com\(route)/device/sendCommand", Self.body(for: command, to: robot, id: .random(in: 1000...9999))
        )
        // A veces dice que todo ha ido bien, pero sin la respuesta del robot.
        guard let result = answer["result"] else { throw DreameError.unconfirmed }
        let code = result["code"]?.integer ?? 0
        guard code == 0 else { throw DreameError.refused(code: code, message: "el robot no puede hacerlo ahora") }
    }

    // MARK: - Sesión

    func signIn(with credentials: DreameCredentials) async throws {
        let email = credentials.email.trimmingCharacters(in: .whitespacesAndNewlines)
        let session = DreameSession(email: email, region: credentials.region, accessToken: "", expiresAt: .distantPast)
        try save(await authenticated(session, [
            "grant_type": "password", "type": "account", "username": email,
            "password": Self.hash(ofPassword: credentials.password)
        ]))
    }

    private func save(_ session: DreameSession) throws {
        try secrets.save(session.secret, as: DreameSession.secretName)
    }

    private var stored: DreameSession? { DreameSession(secret: secrets.read(DreameSession.secretName)) }

    /// Cambia una sesión que ha caducado por otra, sin pedir la contraseña.
    private func renewed(_ session: DreameSession) async throws -> DreameSession {
        guard let stored else { throw DreameError.signedOut }
        // Otra petición la ha renovado mientras esta esperaba.
        guard stored.accessToken == session.accessToken else { return stored }
        if let renewal { return try await renewal.value }

        let task = Task {
            guard let token = session.refreshToken else { throw DreameError.expiredSession }
            do {
                let renewed = try await authenticated(
                    session, ["grant_type": "refresh_token", "refresh_token": token]
                )
                // Se puede haber cerrado la sesión mientras tanto.
                guard self.stored != nil else { throw DreameError.signedOut }
                try save(renewed)
                return renewed
            } catch DreameError.wrongCredentials {
                throw DreameError.expiredSession
            }
        }
        renewal = task
        defer { renewal = nil }
        return try await task.value
    }

    /// Pide una sesión, con la contraseña o con otra sesión, y la devuelve completa.
    private func authenticated(_ session: DreameSession, _ fields: [String: String]) async throws -> DreameSession {
        let fields = fields.merging(["platform": "IOS", "scope": "all"]) { field, _ in field }
        let response = try await post(
            Data(Self.form(fields).utf8), as: "application/x-www-form-urlencoded", to: "dreame-auth/oauth/token", in: session
        )
        let status = response.status
        let answer = try? JSONDecoder().decode(JSONValue.self, from: response.data)
        guard let token = answer?["access_token"]?.text else {
            throw switch status {
            case 400, 401, 403:
                DreameError.wrongCredentials(answer: answer?["error_description"]?.text ?? answer?["msg"]?.text)
            case 429: DreameError.tooManyRequests
            case 500...: ServiceError.http(status)
            default: DreameError.unknownAnswer(status: status)
            }
        }
        var session = session
        session.accessToken = token
        session.refreshToken = answer?["refresh_token"]?.text ?? session.refreshToken
        session.expiresAt = .now.addingTimeInterval(answer?["expires_in"]?.number ?? 3600)
        session.tenant = answer?["tenant_id"]?.text ?? session.tenant
        // La cuenta puede estar en otra región que la elegida: Dreame dice cuál es la suya.
        session.region = answer?["region"]?.text.flatMap { DreameRegion(rawValue: $0.lowercased()) } ?? session.region
        return session
    }

    // MARK: - Peticiones

    private func request(_ path: String, _ parameters: [String: JSONValue]) async throws -> JSONValue {
        guard var session = stored else { throw DreameError.signedOut }
        if session.expiresAt < .now.addingTimeInterval(120) { session = try await renewed(session) }
        let body = Data(JSONValue.object(parameters).json.utf8)
        do {
            return try Self.content(of: await post(body, as: "application/json", to: path, in: session))
        } catch DreameError.expiredSession {
            // Dreame la ha dado por terminada antes de tiempo.
            session = try await renewed(session)
            return try Self.content(of: await post(body, as: "application/json", to: path, in: session))
        }
    }

    private func post(
        _ body: Data, as type: String, to path: String, in session: DreameSession
    ) async throws -> HTTPResponse {
        // El puerto no es el habitual: en el 443 no contesta nadie.
        guard let url = URL(string: "https://\(session.region.rawValue).iot.dreame.tech:13267/\(path)") else {
            throw ServiceError.connectionFailed
        }
        var request = HTTPRequest(url: url, method: "POST", body: body)
        request.headers = ["Authorization": Self.client, "Tenant-Id": session.tenant, "Content-Type": type]
        if !session.accessToken.isEmpty { request.headers["Dreame-Auth"] = session.accessToken }
        return try await http.response(to: request)
    }

    /// Con lo que la nube reconoce a sus aplicaciones. Es público e igual para todas las cuentas.
    private static let client = "Basic ZHJlYW1lX2FwcHYxOkFQXmR2QHpAU1FZVnhOODg="

    /// La nube no espera la contraseña, sino esta huella.
    static func hash(ofPassword password: String) -> String {
        Insecure.MD5.hash(data: Data("\(password)RAylYC%fmSKp7%Tq".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// Formulario web, con los campos en orden alfabético.
    static func form(_ fields: [String: String]) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return fields.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: plain) ?? "")" }
            .joined(separator: "&")
    }

    static func body(for command: VacuumCommand, to robot: VacuumState, id: Int) -> [String: JSONValue] {
        // El robot y el número de la orden van repetidos, dentro y fuera: es como lo espera la nube.
        let header: [String: JSONValue] = ["did": .text(robot.dreameID), "id": .number(Double(id))]
        let action = JSONValue.object([
            "did": .text(robot.dreameID), "in": .list([]),
            "siid": .number(Double(command.action.service)), "aiid": .number(Double(command.action.number))
        ])
        let data = header.merging(["method": .text("action"), "params": action]) { field, _ in field }
        return header.merging(["data": .object(data)]) { field, _ in field }
    }

    // MARK: - Respuestas

    /// Contenido de una respuesta correcta.
    static func content(of response: HTTPResponse) throws -> JSONValue {
        let status = response.status
        guard let answer = try? JSONDecoder().decode(JSONValue.self, from: response.data), answer.object != nil else {
            throw switch status {
            case 401, 403: DreameError.expiredSession
            case 429: DreameError.tooManyRequests
            case 500...: ServiceError.http(status)
            default: DreameError.unknownAnswer(status: status)
            }
        }
        switch status == 401 ? status : answer["code"]?.integer ?? status {
        case 0, 200..<300:
            return answer["data"] ?? .null
        // El robot no ha contestado a tiempo. No quiere decir que esté desconectado: suele hacer caso igual.
        case 80001, -8:
            throw DreameError.unconfirmed
        case 401, 403:
            throw DreameError.expiredSession
        case 429:
            throw DreameError.tooManyRequests
        case let code:
            throw DreameError.refused(code: code, message: answer["msg"]?.text ?? "sin explicación")
        }
    }

    /// Robots aspiradores que hay en la lista de aparatos de la cuenta.
    static func listings(in answer: JSONValue) throws -> [VacuumListing] {
        // Sin lista no es que no haya robots: es que ya no se entiende la respuesta.
        guard let records = answer["page"]?["records"]?.list ?? answer["records"]?.list else {
            throw DreameError.unknownAnswer(status: 200)
        }
        return records.compactMap { record in
            guard let id = record["did"].flatMap(identifier), let model = record["model"]?.text,
                  model.contains(".vacuum.")
            else { return nil }
            let product = record["deviceInfo"]?["displayName"]?.text.flatMap(filled)
            var state = VacuumState(
                dreameID: id, model: model,
                // El primer tramo del servidor del robot: «10000.mt.eu.iot.dreame.tech:19973».
                route: record["bindDomain"]?.text?.prefixMatch(of: /[A-Za-z0-9]+/).map { String($0.output) } ?? "",
                isOnline: false
            )
            state.isOnline = record["online"]?.bool ?? false
            state[.battery] = record["battery"]?.integer
            state[.state] = record["latestStatus"]?.integer
            return VacuumListing(
                name: record["customName"]?.text.flatMap(filled) ?? product ?? "Robot aspirador",
                modelName: product.map(commercialName) ?? "Robot aspirador Dreame",
                state: state
            )
        }
    }

    /// Valor de cada propiedad. Los números llegan como texto.
    static func values(in answer: JSONValue) -> [String: Int] {
        let properties = (answer.list ?? []).compactMap { property -> (String, Int)? in
            guard let key = property["key"]?.text, let value = property["value"]?.integer else { return nil }
            return (key, value)
        }
        return Dictionary(properties) { _, last in last }
    }

    private static func identifier(_ value: JSONValue) -> String? {
        value.text ?? value.integer.map(String.init)
    }

    private static func filled(_ text: String) -> String? { text.isEmpty ? nil : text }

    /// «L40 Ultra» a secas no dice de qué marca es.
    private static func commercialName(_ name: String) -> String {
        name.localizedCaseInsensitiveContains("dreame") ? name : "Dreame \(name)"
    }
}
