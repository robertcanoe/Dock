import Foundation

/// Propiedad de un aparato («data point») y qué valores admite, según su modelo en Tuya.
struct TuyaProperty: Codable, Hashable, Sendable {
    let code: String
    var isWritable = true
    /// Tipo de dato según Tuya: `bool`, `value`, `enum`, `string`…
    var type: String?
    /// Límites y paso de una propiedad numérica, sin aplicar la escala.
    var minimum: Double?
    var maximum: Double?
    var step: Double?
    /// Decimales implícitos: con escala 1, `220` son 22,0.
    var scale = 0
    /// Valores posibles de una propiedad con opciones.
    var options: [String] = []

    /// Convierte entre el valor de Tuya y la magnitud real.
    var factor: Double { (0..<max(scale, 0)).reduce(1) { value, _ in value * 10 } }
}

/// Aparato de la cuenta de Smart Life: qué es, qué sabe hacer y cómo está.
struct SmartHomeState: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case light
        case airConditioner
        case doorbell
        /// Cualquier otro: se enseña si está conectado y, si se puede, su interruptor.
        case other

        var id: Self { self }
    }

    /// Identificador en Tuya.
    let tuyaID: String
    /// Categoría de Tuya: `dj` para las bombillas, `kt` para los aires…
    let category: String
    var kind: Kind
    var isOnline: Bool {
        didSet { if isOnline { lastOnline = .now } }
    }
    var values: [String: JSONValue] = [:]
    /// Lo que admite cada propiedad. Vacío si todavía no se ha podido leer su modelo.
    var properties: [TuyaProperty] = []
    /// Hay un firmware nuevo, que se instala desde la app de Smart Life.
    var hasFirmwareUpdate = false
    /// Última vez que Dock lo ha visto conectado. Tuya no dice cuándo se desconectó.
    var lastOnline: Date?

    /// Avisa de una avería. Cada fabricante numera las suyas, así que no se sabe cuál es.
    var hasFault: Bool { values["fault"]?.number ?? 0 != 0 }

    func property(_ codes: [String]) -> TuyaProperty? {
        for code in codes {
            if let property = properties.first(where: { $0.code == code }) { return property }
            if values[code] != nil { return TuyaProperty(code: code) }
        }
        return nil
    }
}

extension SmartHomeState.Kind {
    private static let lights: Set = ["dj", "dd", "dc", "xdd", "fwd", "fsd", "gyd", "tgq", "tyndj"]
    private static let airConditioners: Set = ["kt", "ktkzq"]
    private static let doorbells: Set = ["wxml"]

    /// Qué es un aparato por su categoría o, si Tuya le ha puesto una genérica, por su nombre.
    init(category: String, name: String) {
        let name = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        self = if Self.lights.contains(category) {
            .light
        } else if Self.airConditioners.contains(category) {
            .airConditioner
        } else if Self.doorbells.contains(category) || ["timbre", "doorbell", "chime"].contains(where: name.contains) {
            .doorbell
        } else {
            .other
        }
    }

    var title: String {
        switch self {
        case .light: "Luz"
        case .airConditioner: "Aire acondicionado"
        case .doorbell: "Timbre"
        case .other: "Otro aparato"
        }
    }
}
