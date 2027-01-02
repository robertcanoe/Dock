import SwiftUI

/// Tarjeta de un dispositivo en la cuadrícula: su imagen, el nombre y cómo está.
struct DeviceCardView: View {
    let device: Device
    var issue: String?
    /// `nil` si no tiene ninguna conexión que comprobar.
    var connection: DeviceConnection?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 6) {
                // El punto y la batería van en su propia línea para que nada toque la imagen.
                HStack {
                    if let connection { StatusDot(connection: connection) }
                    Spacer(minLength: 0)
                    if let battery = device.battery { BatteryLabel(battery: battery) }
                }
                .frame(minHeight: 15)
                DeviceImage(device, isConnected: connection == .online)
                    .frame(maxWidth: .infinity)
                    .frame(height: 104)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(device.name)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    DeviceMenuSlot()
                }
                DeviceStatusLine(status: device.status(issue: issue))
            }
            // VoiceOver lee primero de qué dispositivo se trata y luego su batería.
            .accessibilitySortPriority(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
    }
}

/// Fila de un dispositivo en la vista de lista y en la búsqueda.
struct DeviceRowView: View {
    let device: Device
    var issue: String?
    var connection: DeviceConnection?
    /// Deja sitio para el botón de tres puntos.
    var hasMenu = false

    var body: some View {
        AdaptiveRow {
            DeviceThumbnail(device)
                .overlay(alignment: .topLeading) {
                    if let connection { StatusDot(connection: connection).offset(x: -3, y: -3) }
                }
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                DeviceStatusLine(status: device.status(issue: issue))
            }
            // Como en la tarjeta, VoiceOver lee primero de qué dispositivo se trata.
            .accessibilitySortPriority(1)
        } trailing: {
            HStack(spacing: 12) {
                if let battery = device.battery { BatteryReading(battery: battery) }
                if hasMenu { DeviceMenuSlot() }
            }
        }
        .glassCard(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
    }
}

/// Hueco para el botón de tres puntos dentro de una tarjeta. El botón se pone encima desde fuera, con
/// `deviceMenu(for:)`, para que tocarlo no abra también la ficha.
struct DeviceMenuSlot: View {
    var body: some View {
        DeviceMenuIcon()
            .hidden()
            .anchorPreference(key: Position.self, value: .center) { $0 }
            .keepsItsTouches()
    }

    struct Position: PreferenceKey {
        static var defaultValue: Anchor<CGPoint>? { nil }

        static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) {
            value = value ?? nextValue()
        }
    }
}

extension View {
    /// Coloca el botón de tres puntos en el `DeviceMenuSlot` de esta vista, si tiene uno.
    func deviceMenu(for device: Device) -> some View {
        overlayPreferenceValue(DeviceMenuSlot.Position.self) { position in
            GeometryReader { proxy in
                if let position { DeviceMenu(device: device).position(proxy[position]) }
            }
        }
    }
}

private struct DeviceMenuIcon: View {
    var body: some View {
        Image(systemName: "ellipsis").font(.callout.weight(.bold))
    }
}

/// Botón de tres puntos con las acciones de un dispositivo.
private struct DeviceMenu: View {
    let device: Device

    var body: some View {
        Menu {
            DeviceMenuItems(device: device)
        } label: {
            DeviceMenuIcon()
                .foregroundStyle(Color.primary)
                .frame(minWidth: 36, minHeight: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Opciones de \(device.name)")
    }
}

/// Acciones de un dispositivo, para el botón de tres puntos.
private struct DeviceMenuItems: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
        if let home = device.home, home.isOnline, let isOn = home.isOn {
            Button(isOn ? "Apagar" : "Encender", systemImage: "power") {
                model.control(device.id) { $0.turning(on: !isOn) }
            }
        }
        if let robot = device.vacuum {
            ForEach([VacuumCommand.start, .pause, .dock].filter(robot.allows), id: \.self) { command in
                Button(robot.title(of: command), systemImage: command.symbolName) {
                    model.send(command, to: device.id)
                }
            }
        }
        if let dish = device.starlink {
            Picker("Conectar", selection: access(to: dish)) {
                ForEach(StarlinkAccess.allCases) { Text($0.title).tag($0) }
            }
        }
        if let version = device.confirmableVersion {
            Button("Ya tengo la \(version)", systemImage: "checkmark") { model.markAsUpdated(device.id) }
        }
        Button("Comprobar ahora", systemImage: "arrow.clockwise") {
            Task { await model.refresh(device.id) }
        }
        Button("Editar", systemImage: "pencil") { navigator.sheet = .edit(device.id) }
        if let host = device.host, host.endpoints.count > 1 {
            Picker("Prioridad", selection: priority(of: host)) {
                ForEach(RemoteHost.Priority.allCases) { Text($0.title).tag($0) }
            }
        }
    }

    private func access(to dish: StarlinkState) -> Binding<StarlinkAccess> {
        Binding(get: { dish.access }, set: { access in Task { await model.setAccess(access, for: device.id) } })
    }

    private func priority(of host: RemoteHost) -> Binding<RemoteHost.Priority> {
        Binding(get: { host.priority }, set: { priority in Task { await model.setPriority(priority, for: device.id) } })
    }
}

#Preview("Tarjetas") {
    ScrollView {
        LazyVGrid(columns: [GridItem(), GridItem()]) {
            ForEach(DemoData.devices()) { DeviceCardView(device: $0, connection: .online) }
        }
        .padding()
    }
    .background { DockBackground() }
}

#Preview("Filas") {
    VStack {
        ForEach(DemoData.devices()) { DeviceRowView(device: $0, connection: .offline) }
    }
    .padding()
    .background { DockBackground() }
}
