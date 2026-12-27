import SwiftUI

/// Tarjeta de un dispositivo en la cuadrícula.
struct DeviceCardView: View {
    let device: Device
    var issue: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 4) {
                DeviceIcon(symbolName: device.symbolName, size: 54)
                Spacer(minLength: 0)
                if let battery = device.battery {
                    BatteryReading(battery: battery)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(device.modelName ?? device.type.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            DeviceStatusLine(status: device.status(issue: issue))
                .frame(minHeight: 32)
        }
        .frame(maxWidth: .infinity, minHeight: 186, alignment: .leading)
        .glassCard()
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
    }
}

/// Fila de un dispositivo en la vista de lista, en la búsqueda y en `Updates`.
struct DeviceRowView: View {
    let device: Device
    var issue: String?

    var body: some View {
        HStack(spacing: 14) {
            DeviceIcon(symbolName: device.symbolName, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                DeviceStatusLine(status: device.status(issue: issue))
            }
            if let battery = device.battery {
                BatteryReading(battery: battery)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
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
