import SwiftUI

/// Tarjeta de un dispositivo en la cuadrícula: su imagen, el nombre y cómo está.
struct DeviceCardView: View {
    let device: Device
    var issue: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DeviceImage(device.artwork)
                .frame(maxWidth: .infinity)
                // Con batería, la imagen baja un poco para dejarle sitio encima.
                .frame(height: device.battery == nil ? 118 : 100)
                .padding(.top, device.battery == nil ? 4 : 22)
                .overlay(alignment: .topTrailing) {
                    if let battery = device.battery { BatteryReading(battery: battery) }
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.trailing, DeviceMenu.size)
                DeviceStatusLine(status: device.status(issue: issue))
            }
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

    var body: some View {
        AdaptiveRow {
            DeviceImage(device.artwork)
                .frame(width: 66, height: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                DeviceStatusLine(status: device.status(issue: issue))
            }
            Spacer(minLength: 0)
            if let battery = device.battery {
                BatteryReading(battery: battery)
            }
        }
        .glassCard(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
    }
}

/// Botón de tres puntos con las acciones de un dispositivo.
struct DeviceMenu: View {
    static let size: CGFloat = 34

    let device: Device

    var body: some View {
        Menu {
            DeviceMenuItems(device: device)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: Self.size, height: Self.size)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Opciones de \(device.name)")
    }
}

/// Acciones de un dispositivo, para el botón de tres puntos y el menú contextual.
struct DeviceMenuItems: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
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

    private func priority(of host: RemoteHost) -> Binding<RemoteHost.Priority> {
        Binding(get: { host.priority }, set: { priority in Task { await model.setPriority(priority, for: device.id) } })
    }
}

#Preview("Tarjetas") {
    ScrollView {
        LazyVGrid(columns: [GridItem(), GridItem()]) {
            ForEach(DemoData.devices()) { DeviceCardView(device: $0) }
        }
        .padding()
    }
    .background { DockBackground() }
}

#Preview("Filas") {
    VStack {
        ForEach(DemoData.devices()) { DeviceRowView(device: $0) }
    }
    .padding()
    .background { DockBackground() }
}
