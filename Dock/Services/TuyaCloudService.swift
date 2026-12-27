import Foundation

/// Nube de Tuya, la que usa Smart Life, con la clave personal del usuario.
///
/// Es la API para usuarios de tuya.ai: con una sola clave da acceso a los aparatos de su cuenta, sin
/// crear un proyecto de desarrollador ni firmar las peticiones.
struct TuyaCloudService: SmartHomeServing {
    let http: any HTTPClient
    /// Se lee en cada petición para que un cambio de clave tenga efecto en el momento.
    let key: @Sendable () -> String?

    func deviceCount() async throws -> Int {
        Self.summaries(in: try await get("devices/all")).count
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
        return Self.merge(try await get("devices/\(device.tuyaID)/detail"), into: device)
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
        let message = response["msg", "message"]?.text ?? "sin explicación"
        throw switch code {
        case 1010, 1011, 1106, 10010, 401, 403: SmartHomeError.rejectedKey
        case 429, 40000309: SmartHomeError.tooManyRequests
        case 40000901: SmartHomeError.deviceNotFound
        default: SmartHomeError.refused(code: code, message: message)
        }
    }

    static func summaries(in result: TuyaValue) -> [SmartHomeListing] {
        let items = result.list ?? result.object?.values.lazy.compactMap(\.list).first { !$0.isEmpty } ?? []
        return items.compactMap { item in
            guard let id = item["device_id", "id"]?.text, let name = item["name", "custom_name"]?.text else { return nil }
            let category = item["category", "category_code"]?.text ?? ""
            return SmartHomeListing(name: name, state: merge(item, into: SmartHomeState(
                tuyaID: id,
                category: category,
                kind: SmartHomeState.Kind(category: category, name: name),
                isOnline: false
            )))
        }
    }

    /// Añade a un aparato lo que diga una respuesta: si está en línea y el valor de sus propiedades, que
    /// llegan como un objeto o como una lista de códigos y valores.
    static func merge(_ detail: TuyaValue, into device: SmartHomeState) -> SmartHomeState {
        var device = device
        device.updatedAt = .now
        if let isOnline = detail["online", "is_online"]?.bool { device.isOnline = isOnline }

        var latest = detail["update_time", "last_online_time", "active_time"].flatMap(date)
        let properties = detail["properties", "status"]
        for item in properties?.list ?? [] {
            guard let code = item["code"]?.text, let value = item["value"] else { continue }
            device.values[code] = value
            if let time = item["time"].flatMap(date) { latest = max(latest ?? time, time) }
        }
        if properties?.list == nil, let values = properties?.object {
            device.values.merge(values) { _, new in new }
        }
        device.lastActivity = latest ?? device.lastActivity
        return device
    }

    /// Fecha en segundos o en milisegundos: Tuya usa las dos.
    private static func date(_ value: TuyaValue) -> Date? {
        guard let time = value.number, time > 0 else { return nil }
        return Date(timeIntervalSince1970: time > 100_000_000_000 ? time / 1000 : time)
    }

    /// Qué sabe hacer un aparato. El modelo llega como un texto con otro JSON dentro.
    static func properties(inModel result: TuyaValue) -> [TuyaProperty] {
        let model = result["model"]?.object.map(TuyaValue.object) ?? result
        let services = model["services"]?.list ?? [model]
        return services.flatMap { $0["properties"]?.list ?? [] }.compactMap { property in
            guard let code = property["code"]?.text else { return nil }
            let specification = property["typeSpec", "type_spec"] ?? .null
            return TuyaProperty(
                code: code,
                isWritable: property["accessMode", "access_mode"]?.text != "ro",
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
