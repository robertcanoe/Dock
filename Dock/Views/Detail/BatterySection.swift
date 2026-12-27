import SwiftUI

/// Bloque de batería: porcentaje, estado de carga, última lectura y de dónde sale.
struct BatterySection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model
    @State private var isSettingUp = false

    var body: some View {
        DetailSection(title: "Batería", systemImage: device.battery?.symbolName ?? "battery.0percent") {
            if let battery = device.battery {
                HStack(alignment: .firstTextBaseline) {
                    Text(battery.level, format: .percent)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Spacer()
                    if let state = battery.state.title {
                        Text(state)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(battery.tint)
                    }
                }
                BatteryBar(battery: battery)
                Text("Última lectura: \(battery.readAt, format: .relative(presentation: .named))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if device.type == .corosWatch {
                let link = model.linkDescription(for: device)
                Label(link.text, systemImage: link.symbolName)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if device.type == .iPad { iPadSource }
        }
        .sheet(isPresented: $isSettingUp) { BatterySetupSheet(deviceID: device.id) }
    }

    @ViewBuilder
    private var iPadSource: some View {
        if device.batteryFile == nil {
            Text("iOS no deja leer la batería de otro dispositivo, pero el iPad puede apuntarla en iCloud Drive con un atajo. "
                + "No hay que instalar nada ni queda nada en marcha.")
                .font(.subheadline)
            QuickActionButton(title: "Configurar batería", systemImage: "slider.horizontal.3") { isSettingUp = true }
        } else {
            let issue = model.batteryIssues[device.id]
            HStack(spacing: 12) {
                Label(
                    issue ?? "La apunta un atajo del iPad en iCloud Drive.",
                    systemImage: issue == nil ? "icloud" : "exclamationmark.triangle"
                )
                .foregroundStyle(issue == nil ? .secondary : DockTheme.warning)
                Spacer(minLength: 0)
                Button("Configurar") { isSettingUp = true }
                    .fontWeight(.semibold)
            }
            .font(.footnote)
        }
    }
}

private struct BatteryBar: View {
    let battery: BatteryInfo

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(battery.tint.opacity(0.16))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(battery.tint.gradient)
                        .frame(width: max(proxy.size.height, proxy.size.width * CGFloat(battery.level) / 100))
                }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }
}

private extension DevicesViewModel {
    /// Explica en una línea cómo está la conexión con el reloj.
    func linkDescription(for device: Device) -> (text: String, symbolName: String) {
        guard let linked = device.coros?.watch else {
            return ("Sin vincular. Búscalo en Nearby para leer su batería.", "link.badge.plus")
        }
        switch watch.status {
        case .poweredOff:
            return ("El Bluetooth está apagado.", "antenna.radiowaves.left.and.right.slash")
        case .unauthorized:
            return ("Dock no tiene permiso para usar el Bluetooth.", "hand.raised")
        case .unsupported:
            return ("Este dispositivo no tiene Bluetooth.", "antenna.radiowaves.left.and.right.slash")
        case .idle, .starting, .ready:
            break
        }
        return switch watch.connection(to: linked.id) {
        case .connected: ("Conectado por Bluetooth.", "checkmark.circle")
        case .connecting: ("Conectando con el reloj…", "dot.radiowaves.left.and.right")
        case .outOfRange: ("Fuera de alcance. Se conectará cuando esté cerca.", "location.slash")
        case .disconnected: ("Desconectado.", "link")
        case .failed(let message): (message, "exclamationmark.triangle")
        }
    }
}
