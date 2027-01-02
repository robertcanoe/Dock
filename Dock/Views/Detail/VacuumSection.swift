import SwiftUI

/// Mapa, controles y estado de un robot aspirador.
struct VacuumSection: View {
    let deviceID: Device.ID
    let robot: VacuumState

    @State private var monitor = VacuumMapMonitor()

    var body: some View {
        if !robot.isOnline {
            IssueBanner(message: "No responde. Comprueba que está encendido y que le llega el wifi.")
        } else if let problem = robot.problem {
            IssueBanner(message: problem.message, tint: problem.isFault ? DockTheme.danger : DockTheme.warning)
        } else if robot.activity == .error {
            IssueBanner(message: "Se ha parado. En la app de Dreamehome verás por qué.", tint: DockTheme.danger)
        }
        VacuumMapSection(deviceID: deviceID, robot: robot, monitor: monitor)
        ControlsSection(deviceID: deviceID, robot: robot, startsFromTheMap: monitor.map != nil)
        StatusSection(robot: robot)
    }
}

private struct StatusSection: View {
    let robot: VacuumState

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DetailSection(title: "Estado y batería", systemImage: robot.battery?.symbolName ?? "battery.0percent") {
            if let battery = robot.battery {
                BatteryGauge(battery: battery)
            } else {
                Text("Todavía no ha dicho cuánta batería tiene.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if robot[.cleanedArea] != nil || robot[.cleaningTime] != nil {
                Text(robot.isCleaningUnderway ? "Limpieza en marcha" : "Última limpieza")
                    .font(.subheadline)
                    .padding(.top, 2)
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    if let area = robot[.cleanedArea] {
                        MetricTile(value: area.squareMeters, title: "Área", systemImage: "square.dashed")
                    }
                    if let minutes = robot[.cleaningTime] {
                        MetricTile(value: minutes.asMinutes, title: "Tiempo", systemImage: "clock")
                    }
                }
            }
            if !robot.isOnline, let lastOnline = robot.lastOnline {
                Text("Última vez online: \(lastOnline, format: .relative(presentation: .named))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Un dato con su nombre, para poner varios en fila.
private struct MetricTile: View {
    let value: String
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(minWidth: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.headline)
                    .monospacedDigit()
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct ControlsSection: View {
    let deviceID: Device.ID
    let robot: VacuumState
    /// El mapa ya tiene su botón para empezar. Aquí otro que limpia toda la casa se pulsaría sin querer.
    let startsFromTheMap: Bool

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Todos en una fila, para tenerlos a mano sin deslizar. Con letra grande, de dos en dos.
    private var rows: [[VacuumCommand]] {
        let canStart = !startsFromTheMap || robot.activity == .paused
        let commands: [VacuumCommand] = (canStart ? [.start] : []) + [.pause, .dock, .locate]
        guard dynamicTypeSize.isAccessibilitySize else { return [commands] }
        return stride(from: 0, to: commands.count, by: 2).map { Array(commands[$0..<min($0 + 2, commands.count)]) }
    }

    var body: some View {
        DetailSection(title: "Controles", systemImage: "playpause") {
            VStack(spacing: 8) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self) { command in
                            CommandButton(title: robot.title(of: command), systemImage: command.symbolName) {
                                model.send(command, to: deviceID)
                            }
                            .disabled(!robot.allows(command))
                        }
                    }
                    // Todos los de una fila, tan altos como el que ocupa dos líneas.
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct CommandButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    /// Localizar el robot no cambia nada en pantalla: el icono se mueve para que se note que se ha pulsado.
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .symbolEffect(.bounce, value: taps)
                    .frame(height: 24)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.tint)
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

extension VacuumState {
    func title(of command: VacuumCommand) -> String {
        switch command {
        case .start: activity == .paused ? "Reanudar" : "Limpiar"
        case .clean: "Limpiar"
        case .pause: "Pausar"
        case .dock: "Volver a la base"
        case .locate: "Localizar"
        }
    }
}

extension VacuumCommand {
    var symbolName: String {
        switch self {
        case .start, .clean: "play.fill"
        case .pause: "pause.fill"
        case .dock: "house.fill"
        case .locate: "speaker.wave.2.fill"
        }
    }
}

private extension Int {
    /// «23 m²», sin que la unidad pueda quedarse sola en otra línea.
    var squareMeters: String { "\(formatted())\u{00A0}m²" }

    /// «28 min» o «1 h 12 min».
    var asMinutes: String {
        Duration.seconds(self * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

#Preview {
    DeviceDetailSheet(deviceID: DemoData.vacuum().id).dockPreview()
}
