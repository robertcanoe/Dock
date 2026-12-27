import Foundation

/// Dato cualquiera de la API de Tuya. Cada aparato define sus propias propiedades, así que no se puede
/// fijar un tipo de antemano.
enum TuyaValue: Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case text(String)
    case list([TuyaValue])
    case object([String: TuyaValue])

    var bool: Bool? {
        switch self {
        case .bool(let value): value
        case .number(let value): value != 0
        case .text(let value): Bool(value.lowercased())
        default: nil
        }
    }

    var number: Double? {
        switch self {
        case .number(let value): value
        case .text(let value): Double(value)
        default: nil
        }
    }

    var text: String? {
        if case .text(let value) = self { value } else { nil }
    }

    var list: [TuyaValue]? {
        if case .list(let value) = self { value } else { nil }
    }

    /// Objeto, aunque venga metido en un texto: Tuya manda así los colores y el modelo de los aparatos.
    var object: [String: TuyaValue]? {
        switch self {
        case .object(let value): value
        case .text(let value): (try? JSONDecoder().decode(TuyaValue.self, from: Data(value.utf8)))?.plainObject
        default: nil
        }
    }

    private var plainObject: [String: TuyaValue]? {
        if case .object(let value) = self { value } else { nil }
    }

    /// Primer valor que exista entre varios nombres posibles.
    subscript(keys: String...) -> TuyaValue? {
        guard let object else { return nil }
        return keys.lazy.compactMap { object[$0] }.first { $0 != .null }
    }
}

extension TuyaValue: Codable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .text(value)
        } else if let value = try? container.decode([TuyaValue].self) {
            self = .list(value)
        } else {
            self = .object(try container.decode([String: TuyaValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        // Tuya rechaza `22.0` en las propiedades enteras.
        case .number(let value): if let whole = Int(exactly: value) { try container.encode(whole) } else { try container.encode(value) }
        case .text(let value): try container.encode(value)
        case .list(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    /// JSON compacto con las claves ordenadas.
    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
