import Foundation

/// Color de una luz: tono de 0 a 360 y saturación y brillo de 0 a 1.
struct LightColor: Hashable, Sendable {
    var hue: Double
    var saturation: Double
    var brightness: Double

    /// Cómo escribe el color cada aparato.
    enum Format: Hashable, Sendable {
        /// Objeto con `h`, `s` y `v`, estos dos hasta el máximo indicado.
        case object(maximum: Double)
        /// El mismo objeto dentro de un texto.
        case text(maximum: Double)
        /// Doce cifras hexadecimales, cuatro por componente, con máximos de 360 y 1000.
        case hex
        /// Catorce cifras hexadecimales: el color en RGB y luego el tono, la saturación y el brillo.
        case legacyHex
    }
}

extension LightColor {
    init?(_ value: TuyaValue, format: Format) {
        switch format {
        case .object(let maximum), .text(let maximum):
            guard let hue = value["h"]?.number, let saturation = value["s"]?.number, let brightness = value["v"]?.number
            else { return nil }
            self.init(hue: hue, saturation: saturation / maximum, brightness: brightness / maximum)
        case .hex:
            guard let parts = Self.hexParts(of: value.text, lengths: [4, 4, 4]) else { return nil }
            self.init(hue: parts[0], saturation: parts[1] / 1000, brightness: parts[2] / 1000)
        case .legacyHex:
            guard let parts = Self.hexParts(of: value.text, lengths: [6, 4, 2, 2]) else { return nil }
            self.init(hue: parts[1], saturation: parts[2] / 255, brightness: parts[3] / 255)
        }
    }

    func value(in format: Format) -> TuyaValue {
        // Con el brillo a cero algunas bombillas se apagan y otras rechazan la orden.
        let brightness = max(brightness, 0.01)
        func components(_ maximum: Double) -> TuyaValue {
            .object([
                "h": .number(hue.rounded()),
                "s": .number((saturation * maximum).rounded()),
                "v": .number((brightness * maximum).rounded())
            ])
        }
        func hex(_ value: Double, _ length: Int) -> String {
            let digits = String(Int(value.rounded()), radix: 16)
            return String(repeating: "0", count: max(length - digits.count, 0)) + digits
        }
        switch format {
        case .object(let maximum):
            return components(maximum)
        case .text(let maximum):
            return .text(components(maximum).json)
        case .hex:
            return .text(hex(hue, 4) + hex(saturation * 1000, 4) + hex(brightness * 1000, 4))
        case .legacyHex:
            let rgb = [5.0, 3, 1].map { sector in
                // Conversión habitual de HSV a RGB, componente a componente.
                let k = (sector + hue / 60).truncatingRemainder(dividingBy: 6)
                return hex(255 * brightness * (1 - saturation * max(0, min(k, 4 - k, 1))), 2)
            }
            return .text(rgb.joined() + hex(hue, 4) + hex(saturation * 255, 2) + hex(brightness * 255, 2))
        }
    }

    private static func hexParts(of text: String?, lengths: [Int]) -> [Double]? {
        guard var rest = text.map({ $0[...] }), rest.count == lengths.reduce(0, +) else { return nil }
        var parts: [Double] = []
        for length in lengths {
            guard let part = Int(rest.prefix(length), radix: 16) else { return nil }
            parts.append(Double(part))
            rest = rest.dropFirst(length)
        }
        return parts
    }
}
