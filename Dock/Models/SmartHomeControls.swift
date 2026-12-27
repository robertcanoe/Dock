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
        let power = property(["switch_led", "switch", "switch_led_1", "switch_1", "Power", "power"])
        return power?.isWritable == true ? power : nil
    }

    /// `nil` si no se puede encender y apagar.
    var isOn: Bool? { power.flatMap { values[$0.code]?.bool } }

    func turning(on: Bool) -> SmartHomeCommand? { power.map { [$0.code: .bool(on)] } }

    /// Añade el encendido a una orden si el aparato está apagado.
    func turnedOn(_ command: SmartHomeCommand?) -> SmartHomeCommand? {
        guard isOn == false, let on = turning(on: true) else { return command }
        return command?.merging(on) { command, _ in command }
    }
}

// MARK: - Luces

extension SmartHomeState {
    private var brightnessProperty: TuyaProperty? { property(["bright_value_v2", "bright_value", "bright_value_1"]) }
    private var colorProperty: TuyaProperty? { property(["colour_data_v2", "colour_data"]) }
    private var isColorMode: Bool { values["work_mode"]?.text == "colour" }
    /// Da luz blanca. Una bombilla también puede estar con una escena o siguiendo la música.
    var isWhite: Bool { [nil, "white"].contains(values["work_mode"]?.text) }

    var supportsColor: Bool { colorProperty != nil }
    var supportsBrightness: Bool { brightnessProperty != nil || supportsColor }

    /// Color que da ahora mismo, o `nil` si da luz blanca.
    var color: LightColor? {
        guard isColorMode, let property = colorProperty, let value = values[property.code] else { return nil }
        return LightColor(value, format: colorFormat(of: property))
    }

    /// Luz que se ve ahora mismo, blanca o de color, o `nil` si está apagada.
    var light: LightColor? {
        guard kind == .light, isOnline, isOn == true else { return nil }
        return color ?? LightColor(hue: 42, saturation: 0.35, brightness: brightness ?? 1)
    }

    /// Brillo de 0 a 1.
    var brightness: Double? {
        if let color { return color.brightness }
        guard let property = brightnessProperty, let value = values[property.code]?.number else { return nil }
        let (low, high) = brightnessLimits(of: property)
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
        let (low, high) = brightnessLimits(of: property)
        var command: SmartHomeCommand = [property.code: .number((low + (high - low) * level).rounded())]
        // Con una escena puesta, el brillo de la luz blanca no se nota.
        if !isWhite { command["work_mode"] = .text("white") }
        return command
    }

    func setting(_ color: LightColor) -> SmartHomeCommand? {
        guard let property = colorProperty else { return nil }
        return ["work_mode": .text("colour"), property.code: color.value(in: colorFormat(of: property))]
    }

    /// Vuelve a la luz blanca conservando el brillo.
    func settingWhite() -> SmartHomeCommand? {
        guard supportsColor else { return nil }
        var command: SmartHomeCommand = ["work_mode": .text("white")]
        if let property = brightnessProperty {
            let (low, high) = brightnessLimits(of: property)
            command[property.code] = .number((low + (high - low) * (brightness ?? 1)).rounded())
        }
        return command
    }

    /// Las bombillas antiguas van de 25 a 255 y las nuevas, de 10 a 1000. Sin su modelo se sabe por el
    /// nombre de la propiedad o porque el valor ya se pasa de 255.
    private func brightnessLimits(of property: TuyaProperty) -> (low: Double, high: Double) {
        let isNew = property.code.hasSuffix("_v2") || values[property.code]?.number ?? 0 > 255
        let low = property.minimum ?? (isNew ? 10 : 25)
        return (low, max(property.maximum ?? (isNew ? 1000 : 255), low + 1))
    }

    /// Formato en el que el aparato da el color, que es también en el que hay que mandárselo.
    private func colorFormat(of property: TuyaProperty) -> LightColor.Format {
        let value = values[property.code]
        let isNew = property.code.hasSuffix("_v2") || brightnessProperty.map { brightnessLimits(of: $0).high > 255 } == true
        let maximum: Double = isNew ? 1000 : 255
        if case .object? = value { return .object(maximum: maximum) }
        if value?.object != nil { return .text(maximum: maximum) }
        switch value?.text?.count {
        case 12: return .hex
        case 14: return .legacyHex
        default: break
        }
        // Todavía no ha dado ningún color: se decide por el tipo de la propiedad.
        guard property.type == "string" else { return .text(maximum: maximum) }
        return isNew ? .hex : .legacyHex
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
    private static let names: [ClimateMode: Set<String>] = [
        .cool: ["cold", "cool", "cooling", "0"],
        .heat: ["hot", "heat", "heating", "1"],
        .auto: ["auto", "smart", "ai", "2"],
        .fan: ["wind", "fan", "fan_only", "air", "3"],
        .dry: ["wet", "dry", "dehumidify", "dehumidification", "4"]
    ]

    init?(option: String) {
        let option = option.lowercased()
        guard let mode = Self.names.first(where: { $0.value.contains(option) })?.key else { return nil }
        self = mode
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
        return value / temperatureFactor(of: property)
    }

    /// Sin su modelo no se sabe la escala, pero nadie pone el aire a 220 grados.
    private func temperatureFactor(of property: TuyaProperty) -> Double {
        properties.contains(property) ? property.factor : (values[property.code]?.number ?? 0 > 100 ? 10 : 1)
    }

    var temperatureLimits: ClosedRange<Double> {
        guard let property = targetProperty, let low = property.minimum, let high = property.maximum, low < high
        else { return 16...30 }
        let factor = temperatureFactor(of: property)
        return (low / factor)...(high / factor)
    }

    /// Cuánto sube o baja cada pulsación: un grado, o medio si el aparato lo admite.
    var temperatureStep: Double {
        guard let property = targetProperty, let step = property.step else { return 1 }
        return step / temperatureFactor(of: property) == 0.5 ? 0.5 : 1
    }

    func settingTemperature(_ degrees: Double) -> SmartHomeCommand? {
        guard let property = targetProperty else { return nil }
        let limits = temperatureLimits
        let degrees = min(max(degrees, limits.lowerBound), limits.upperBound)
        return [property.code: .number((degrees * temperatureFactor(of: property)).rounded())]
    }

    var climateMode: ClimateMode? { modeProperty.flatMap { values[$0.code]?.text }.flatMap(ClimateMode.init(option:)) }

    /// Modos que admite, en el orden en que se enseñan.
    var climateModes: [ClimateMode] {
        guard let property = modeProperty else { return [] }
        let supported = Set(property.options.compactMap(ClimateMode.init(option:)))
        return ClimateMode.allCases.filter(supported.contains)
    }

    func setting(_ mode: ClimateMode) -> SmartHomeCommand? {
        guard let property = modeProperty,
              let option = property.options.first(where: { ClimateMode(option: $0) == mode })
        else { return nil }
        return [property.code: .text(option)]
    }
}
