import Foundation

/// Nube de Tuya, la que usa Smart Life, con la clave personal del usuario.
///
/// Es la API para usuarios de Tuya (https://tuya.ai/developer/docs): con una sola clave da acceso a los
/// aparatos de su cuenta, sin crear un proyecto de desarrollador ni firmar las peticiones.
struct TuyaCloudService: SmartHomeServing {
    let http: any HTTPClient
    /// Se lee en cada petición para que un cambio de clave tenga efecto en el momento.
    let key: @Sendable () -> String?

    func connections() async throws -> [String: Bool] {
        let states = Self.summaries(in: try await get("devices/all")).map(\.state)
        return Dictionary(states.map { ($0.tuyaID, $0.isOnline) }) { first, _ in first }
    }

    func devices(known: [SmartHomeState]) async throws -> [SmartHomeListing] {
        let summaries = Self.summaries(in: try await get("devices/all"))
        let known = Dictionary(known.map { ($0.tuyaID, $0) }) { first, _ in first }

        return await withTaskGroup(of: (Int, SmartHomeListing).self) { group in
            for (index, summary) in summaries.enumerated() {
                group.addTask {
                    var state = known[summary.state.tuyaID] ?? summary.state
                    state.isOnline = summary.state.isOnline
                    // Si falla uno, los demás se enseñan igual y este se queda con lo último que se sabía.
                    return (index, SmartHomeListing(name: summary.name, state: (try? await refreshed(state)) ?? state))
                }
            }
            var listings: [(Int, SmartHomeListing)] = []
            for await listing in group { listings.append(listing) }
            return listings.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    func refreshed(_ device: SmartHomeState) async throws -> SmartHomeState {
        var device = device
        if device.properties.isEmpty, let model = try? await get("devices/\(device.tuyaID)/model") {
            device.properties = Self.properties(inModel: model)
        }
        let detail = try await get("devices/\(device.tuyaID)/detail")
        // Tuya contesta que todo ha ido bien, pero sin contenido, si el aparato ya no está en la cuenta.
        guard detail != .null else { throw SmartHomeError.deviceNotFound }
        return Self.merge(detail, into: device)
    }

    func send(_ command: SmartHomeCommand, to device: SmartHomeState) async throws {
        // Tuya espera las propiedades como un texto con el JSON dentro, no como un objeto.
        let body = TuyaValue.object(["properties": .text(TuyaValue.object(command).json)])
        _ = try await request("devices/\(device.tuyaID)/shadow/properties/issue", method: "POST", body: body)
    }

    // MARK: - Peticiones

    private func get(_ path: String) async throws -> TuyaValue {
        try await request(path, method: "GET", body: nil)
    }

    private func request(_ path: String, method: String, body: TuyaValue?) async throws -> TuyaValue {
        guard let key = key(), !key.isEmpty else { throw SmartHomeError.missingKey }
        guard let server = Self.server(for: key) else { throw SmartHomeError.malformedKey }
        var request = HTTPRequest(url: server.appending(path: "v1.0/end-user").appending(path: path), method: method)
        request.headers = ["Authorization": "Bearer \(key)", "Content-Type": "application/json"]
        request.body = body.map { Data($0.json.utf8) }
        let (data, status) = try await http.response(to: request)
        return try Self.result(in: data, status: status)
    }

    /// Las dos letras que siguen a `sk-` dicen en qué centro de datos está la cuenta.
    static func server(for key: String) -> URL? {
        guard let match = key.prefixMatch(of: /sk-([A-Za-z]{2})/) else { return nil }
        return URL(string: "https://\(hosts[match.output.1.uppercased()] ?? europe)")
    }

    private static let europe = "openapi.tuyaeu.com"
    private static let hosts = [
        "AY": "openapi.tuyacn.com",
        "AZ": "openapi.tuyaus.com",
        "UE": "openapi-ueaz.tuyaus.com",
        "EU": europe,
        "WE": "openapi-weaz.tuyaeu.com",
        "IN": "openapi.tuyain.com",
        "SG": "openapi-sg.iotbing.com"
    ]

    // MARK: - Respuestas

    /// Contenido de una respuesta correcta. Tuya suele contestar 200 también cuando algo falla.
    static func result(in data: Data, status: Int) throws -> TuyaValue {
        guard let response = try? JSONDecoder().decode(TuyaValue.self, from: data), response.object != nil else {
            throw switch status {
            case 200..<300: ServiceError.unexpectedFormat
            case 401, 403: SmartHomeError.rejectedKey
            case 429: SmartHomeError.tooManyRequests
            default: ServiceError.http(status)
            }
        }
        if response["success"]?.bool == true { return response["result"] ?? .null }

        let code = response["code"]?.number.flatMap { Int(exactly: $0) } ?? status
        let message = response["msg"]?.text ?? "sin explicación"
        throw switch code {
        case 1010, 10010, 401, 403: SmartHomeError.rejectedKey
        case 429: SmartHomeError.tooManyRequests
        case 40000901: SmartHomeError.deviceNotFound
        default: SmartHomeError.refused(code: code, message: message)
        }
    }

    static func summaries(in result: TuyaValue) -> [SmartHomeListing] {
        (result["devices"]?.list ?? []).compactMap { item in
            guard let id = item["device_id"]?.text, let name = item["name"]?.text else { return nil }
            let category = item["category"]?.text ?? ""
            let state = SmartHomeState(
                tuyaID: id,
                category: category,
                kind: SmartHomeState.Kind(category: category, name: name),
                isOnline: false
            )
            return SmartHomeListing(name: name, state: merge(item, into: state))
        }
    }

    /// Añade a un aparato lo que diga una respuesta: si está conectado, si tiene un firmware nuevo y el
    /// valor de sus propiedades.
    static func merge(_ detail: TuyaValue, into device: SmartHomeState) -> SmartHomeState {
        var device = device
        if let isOnline = detail["online"]?.bool { device.isOnline = isOnline }
        if let hasUpdate = detail["firmware_update_available"]?.bool { device.hasFirmwareUpdate = hasUpdate }
        device.values.merge(detail["properties"]?.object ?? [:]) { _, new in new }
        return device
    }

    /// Qué sabe hacer un aparato. El modelo llega como un texto con otro JSON dentro.
    static func properties(inModel result: TuyaValue) -> [TuyaProperty] {
        let model = result["model"]?.object.map(TuyaValue.object) ?? result
        return (model["services"]?.list ?? []).flatMap { $0["properties"]?.list ?? [] }.compactMap { property in
            guard let code = property["code"]?.text else { return nil }
            let specification = property["typeSpec"] ?? .null
            return TuyaProperty(
                code: code,
                isWritable: property["accessMode"]?.text != "ro",
                type: specification["type"]?.text,
                minimum: specification["min"]?.number,
                maximum: specification["max"]?.number,
                step: specification["step"]?.number,
                scale: specification["scale"]?.number.flatMap { Int(exactly: $0) } ?? 0,
                options: specification["range"]?.list?.compactMap(\.text) ?? []
            )
        }
    }
}
