import Foundation

/// Orden para un aparato: los valores nuevos de una o varias propiedades.
typealias SmartHomeCommand = [String: TuyaValue]

extension SmartHomeState {
    /// Aplica una orden sin esperar a que la nube la confirme.
    func applying(_ command: SmartHomeCommand) -> SmartHomeState {
        var state = self
        state.values.merge(command) { _, new in new }
        return state
    }

    // MARK: - Encendido

    private var power: TuyaProperty? {
        property(["switch_led", "switch", "switch_1", "Power", "power"]).flatMap { $0.isWritable ? $0 : nil }
    }

    /// `nil` si no se puede encender y apagar.
    var isOn: Bool? { power.flatMap { values[$0.code]?.bool } }

    func turning(on: Bool) -> SmartHomeCommand? { power.map { [$0.code: .bool(on)] } }
}

// MARK: - Luces

/// Color de una luz: tono de 0 a 360 y saturación y brillo de 0 a 1.
struct LightColor: Hashable, Sendable {
    var hue: Double
    var saturation: Double
    var brightness: Double
}

extension SmartHomeState {
    private var brightnessProperty: TuyaProperty? { property(["bright_value_v2", "bright_value", "bright_value_1"]) }
    private var colorProperty: TuyaProperty? { property(["colour_data_v2", "colour_data"]) }
    private var isColorMode: Bool { values["work_mode"]?.text == "colour" }

    var supportsColor: Bool { colorProperty != nil }
    var supportsBrightness: Bool { brightnessProperty != nil || supportsColor }

    /// Color que da ahora mismo, o `nil` si da luz blanca.
    var color: LightColor? {
        guard isColorMode, let property = colorProperty, let value = values[property.code],
              let hue = value["h"]?.number, let saturation = value["s"]?.number, let brightness = value["v"]?.number
        else { return nil }
        let top = Self.colorMaximum(of: property)
        return LightColor(hue: hue, saturation: saturation / top, brightness: brightness / top)
    }

    /// Brillo de 0 a 1.
    var brightness: Double? {
        if let color { return color.brightness }
        guard let property = brightnessProperty, let value = values[property.code]?.number else { return nil }
        let (low, high) = Self.brightnessLimits(of: property)
        return min(max((value - low) / (high - low), 0), 1)
    }

    /// Cambia el brillo sin cambiar el color.
    func settingBrightness(_ level: Double) -> SmartHomeCommand? {
        let level = min(max(level, 0.01), 1)
        if var color {
            color.brightness = level
            return setting(color)
        }
        guard let property = brightnessProperty else { return nil }
        let (low, high) = Self.brightnessLimits(of: property)
        return [property.code: .number((low + (high - low) * level).rounded())]
    }

    func setting(_ color: LightColor) -> SmartHomeCommand? {
        guard let property = colorProperty else { return nil }
        let top = Self.colorMaximum(of: property)
        let value = TuyaValue.object([
            "h": .number(color.hue.rounded()),
            "s": .number((color.saturation * top).rounded()),
            "v": .number((max(color.brightness, 0.01) * top).rounded())
        ])
        // Se manda igual que lo da el aparato: unos usan un objeto y otros, un texto con el objeto dentro.
        let isText = values[property.code]?.text != nil
        return ["work_mode": .text("colour"), property.code: isText ? .text(value.json) : value]
    }

    /// Vuelve a la luz blanca conservando el brillo.
    func settingWhite() -> SmartHomeCommand? {
        guard supportsColor else { return nil }
        var command: SmartHomeCommand = ["work_mode": .text("white")]
        if let property = brightnessProperty {
            let (low, high) = Self.brightnessLimits(of: property)
            command[property.code] = .number((low + (high - low) * (brightness ?? 1)).rounded())
        }
        return command
    }

    private static func brightnessLimits(of property: TuyaProperty) -> (low: Double, high: Double) {
        let isSecondVersion = property.code.hasSuffix("_v2")
        let low = property.minimum ?? (isSecondVersion ? 10 : 25)
        let high = property.maximum ?? (isSecondVersion ? 1000 : 255)
        return (low, max(high, low + 1))
    }

    /// La primera versión de los colores va de 0 a 255 y la segunda, de 0 a 1000.
    private static func colorMaximum(of property: TuyaProperty) -> Double {
        property.code.hasSuffix("_v2") ? 1000 : 255
    }
}

// MARK: - Aires acondicionados

enum ClimateMode: String, CaseIterable, Identifiable, Sendable {
    case cool
    case heat
    case auto
    case fan
    case dry

    var id: Self { self }

    var title: String {
        switch self {
        case .cool: "Frío"
        case .heat: "Calor"
        case .auto: "Auto"
        case .fan: "Ventilador"
        case .dry: "Seco"
        }
    }

    var symbolName: String {
        switch self {
        case .cool: "snowflake"
        case .heat: "sun.max.fill"
        case .auto: "arrow.2.circlepath"
        case .fan: "fan.fill"
        case .dry: "drop.fill"
        }
    }

    /// Cada fabricante llama a los modos a su manera.
    init?(option: String) {
        switch option.lowercased() {
        case "cold", "cool", "cooling", "0": self = .cool
        case "hot", "heat", "heating", "1": self = .heat
        case "auto", "smart", "ai", "2": self = .auto
        case "wind", "fan", "fan_only", "air", "3": self = .fan
        case "wet", "dry", "dehumidification", "dehumidify", "4": self = .dry
        default: return nil
        }
    }
}

extension SmartHomeState {
    private var modeProperty: TuyaProperty? { property(["mode", "Mode", "work_mode"]) }
    private var targetProperty: TuyaProperty? { property(["temp_set", "temp_set_c", "TempSet", "temp"]) }
    private var currentProperty: TuyaProperty? { property(["temp_current", "temp_indoor", "TempCurrent"]) }

    /// Temperatura pedida, en grados.
    var targetTemperature: Double? { temperature(of: targetProperty) }
    /// Temperatura que mide el aparato.
    var currentTemperature: Double? { temperature(of: currentProperty) }

    private func temperature(of property: TuyaProperty?) -> Double? {
        guard let property, let value = values[property.code]?.number else { return nil }
        // Sin su modelo no se sabe la escala, pero nadie pone el aire a 220 grados.
        let factor = properties.contains(property) ? property.factor : (value > 100 ? 10 : 1)
        return value / factor
    }

    var temperatureLimits: ClosedRange<Double> {
        guard let property = targetProperty, let low = property.minimum, let high = property.maximum, low < high
        else { return 16...30 }
        return (low / property.factor)...(high / property.factor)
    }

    func settingTemperature(_ degrees: Double) -> SmartHomeCommand? {
        guard let property = targetProperty else { return nil }
        let limits = temperatureLimits
        let factor = properties.contains(property) ? property.factor : ((values[property.code]?.number ?? 0) > 100 ? 10 : 1)
        return [property.code: .number((min(max(degrees, limits.lowerBound), limits.upperBound) * factor).rounded())]
    }

    var climateMode: ClimateMode? { modeProperty.flatMap { values[$0.code]?.text }.flatMap(ClimateMode.init(option:)) }

    /// Modos que admite, en el orden en que se enseñan.
    var climateModes: [ClimateMode] {
        guard let property = modeProperty else { return [] }
        let supported = Set(property.options.compactMap(ClimateMode.init(option:)))
        return supported.isEmpty ? [] : ClimateMode.allCases.filter(supported.contains)
    }

    func setting(_ mode: ClimateMode) -> SmartHomeCommand? {
        guard let property = modeProperty,
              let option = property.options.first(where: { ClimateMode(option: $0) == mode })
        else { return nil }
        return [property.code: .text(option)]
    }
}
