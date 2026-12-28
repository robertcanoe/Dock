import SwiftUI

/// Estado y controles de un aparato de Smart Life, según lo que sea.
struct SmartHomeSection: View {
    let deviceID: Device.ID
    let home: SmartHomeState

    var body: some View {
        if !home.isOnline {
            IssueBanner(message: "No responde. Comprueba que tiene corriente y que le llega el wifi.")
        }
        if home.hasFault {
            IssueBanner(message: "Avisa de una avería. En la app de Smart Life verás cuál es.")
        }
        if home.hasFirmwareUpdate {
            IssueBanner(message: "Hay un firmware nuevo para este aparato. Se instala desde la app de Smart Life.")
        }
        switch home.kind {
        case .light: LightSection(deviceID: deviceID, home: home)
        case .airConditioner: ClimateSection(deviceID: deviceID, home: home)
        case .doorbell, .other: ConnectionSection(deviceID: deviceID, home: home)
        }
    }
}

/// Interruptor de encendido, si el aparato lo tiene.
private struct PowerToggle: View {
    let deviceID: Device.ID
    let home: SmartHomeState

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        if let isOn = home.isOn {
            Toggle(isOn: Binding { isOn } set: { isOn in model.control(deviceID) { $0.turning(on: isOn) } }) {
                Label(home.powerTitle(isOn: isOn), systemImage: "power")
                    .font(.body.weight(.semibold))
            }
            .disabled(!home.isOnline)
        }
    }
}

// MARK: - Luces

private struct LightSection: View {
    let deviceID: Device.ID
    let home: SmartHomeState

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Luz", systemImage: "lightbulb") {
            PowerToggle(deviceID: deviceID, home: home)
            Group {
                if home.supportsBrightness { brightness }
                if home.supportsColor { colors }
            }
            .disabled(!home.isOnline)
        }
    }

    private var brightness: some View {
        VStack(spacing: 6) {
            LabeledContent("Brillo") {
                Text(home.brightness ?? 1, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
            }
            .font(.subheadline)
            .accessibilityHidden(true)
            Slider(value: level, in: 0.01...1) {
                Text("Brillo")
            } minimumValueLabel: {
                Image(systemName: "sun.min").foregroundStyle(.secondary)
            } maximumValueLabel: {
                Image(systemName: "sun.max").foregroundStyle(.secondary)
            }
        }
    }

    /// Al mover el brillo de una luz apagada, se enciende.
    private var level: Binding<Double> {
        Binding {
            home.brightness ?? 1
        } set: { level in
            model.control(deviceID, settling: .milliseconds(400)) { $0.turnedOn($0.settingBrightness(level)) }
        }
    }

    private var colors: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color").font(.subheadline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 36), spacing: 2)], spacing: 6) {
                ForEach(LightSwatch.all) { swatch in
                    SwatchButton(swatch: swatch, isSelected: home.isOn == true && swatch.matches(home)) {
                        model.control(deviceID) { $0.turnedOn(swatch.command(for: $0)) }
                    }
                }
            }
        }
    }
}

/// Color del selector rápido. Sin tono, es la luz blanca.
private struct LightSwatch: Identifiable {
    let name: String
    let hue: Double?

    var id: String { name }

    static let all = [
        LightSwatch(name: "Blanco", hue: nil),
        LightSwatch(name: "Rojo", hue: 0),
        LightSwatch(name: "Naranja", hue: 28),
        LightSwatch(name: "Amarillo", hue: 50),
        LightSwatch(name: "Verde", hue: 125),
        LightSwatch(name: "Azul", hue: 225),
        LightSwatch(name: "Violeta", hue: 270),
        LightSwatch(name: "Rosa", hue: 325)
    ]

    var color: Color {
        guard let hue else { return Color(light: 0xFFF3DC, dark: 0xFFF3DC) }
        return Color(LightColor(hue: hue, saturation: 0.85, brightness: 1))
    }

    func matches(_ home: SmartHomeState) -> Bool {
        guard let hue else { return home.isWhite }
        guard let color = home.color else { return false }
        let distance = abs(hue - color.hue)
        return color.saturation > 0.5 && min(distance, 360 - distance) < 10
    }

    /// Cambia el color sin tocar el brillo.
    func command(for home: SmartHomeState) -> SmartHomeCommand? {
        guard let hue else { return home.settingWhite() }
        return home.setting(LightColor(hue: hue, saturation: 1, brightness: home.brightness ?? 1))
    }
}

private struct SwatchButton: View {
    let swatch: LightSwatch
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(swatch.color.gradient)
                .overlay { Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 1) }
                .padding(isSelected ? 4 : 1)
                .overlay { if isSelected { Circle().strokeBorder(.tint, lineWidth: 2) } }
                .frame(width: 34, height: 34)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(swatch.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Aires acondicionados

private struct ClimateSection: View {
    let deviceID: Device.ID
    let home: SmartHomeState

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DetailSection(title: "Aire acondicionado", systemImage: "air.conditioner.horizontal") {
            PowerToggle(deviceID: deviceID, home: home)
            Group {
                if let target = home.targetTemperature { temperature(target) }
                if !home.climateModes.isEmpty { modes }
            }
            // Apagado, el aparato no hace caso a la temperatura ni al modo.
            .disabled(!home.isOnline || home.isOn == false)
            .opacity(home.isOnline && home.isOn != false ? 1 : 0.45)
        }
    }

    private func temperature(_ target: Double) -> some View {
        HStack(spacing: 12) {
            stepButton("Bajar la temperatura", systemImage: "minus", by: -home.temperatureStep)
                .disabled(target <= home.temperatureLimits.lowerBound)
            VStack(spacing: 0) {
                Text(target.degrees)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText(value: target))
                    .animation(.snappy, value: target)
                if let current = home.currentTemperature {
                    Text("Ahora hay \(current.degrees)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            stepButton("Subir la temperatura", systemImage: "plus", by: home.temperatureStep)
                .disabled(target >= home.temperatureLimits.upperBound)
        }
    }

    /// Varias pulsaciones seguidas se mandan juntas.
    private func stepButton(_ title: String, systemImage: String, by step: Double) -> some View {
        Button {
            model.control(deviceID, settling: .milliseconds(700)) { home in
                home.targetTemperature.flatMap { home.settingTemperature($0 + step) }
            }
        } label: {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 56, height: 56)
                .background(Color.accentColor.opacity(0.13), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
    }

    private var modes: some View {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : home.climateModes.count
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: count), spacing: 8) {
            ForEach(home.climateModes) { mode in
                ModeButton(mode: mode, isSelected: mode == home.climateMode) {
                    model.control(deviceID) { $0.setting(mode) }
                }
            }
        }
    }
}

private struct ModeButton: View {
    let mode: ClimateMode
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: mode.symbolName)
                    .font(.body.weight(.semibold))
                    .frame(height: 22)
                Text(mode.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.65)))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(
                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Timbre y otros

private struct ConnectionSection: View {
    let deviceID: Device.ID
    let home: SmartHomeState

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Conexión", systemImage: "wifi") {
            PowerToggle(deviceID: deviceID, home: home)
            if let connection = model.device(deviceID).flatMap(model.connection) {
                LabeledContent("Estado") { ConnectionLabel(connection: connection) }
            }
            LabeledContent(home.isOnline ? "Comprobado" : "Última vez online") {
                if let lastOnline = home.lastOnline {
                    Text(lastOnline, format: .relative(presentation: .named))
                } else {
                    Text("Sin datos")
                }
            }
        }
    }
}

extension SmartHomeState {
    /// Las luces son femeninas y los demás aparatos, masculinos.
    func powerTitle(isOn: Bool) -> String {
        switch (kind, isOn) {
        case (.light, true): "Encendida"
        case (.light, false): "Apagada"
        case (_, true): "Encendido"
        case (_, false): "Apagado"
        }
    }
}

extension Double {
    /// «22 °C» o «22,5 °C», sin que la unidad pueda quedarse sola en otra línea.
    var degrees: String { "\(formatted(.number.precision(.fractionLength(0...1))))\u{00A0}°C" }
}

#Preview("Luz") {
    DeviceDetailSheet(deviceID: DemoData.smartHome()[0].id).dockPreview()
}

#Preview("Aire") {
    DeviceDetailSheet(deviceID: DemoData.smartHome()[1].id).dockPreview()
}

#Preview("Timbre") {
    DeviceDetailSheet(deviceID: DemoData.smartHome()[2].id).dockPreview()
}
