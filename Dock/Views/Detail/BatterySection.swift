import SwiftUI

/// Bloque de batería: porcentaje, estado de carga, última lectura y, en los relojes, la conexión.
struct BatterySection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Batería", systemImage: device.battery?.symbolName ?? "battery.0percent") {
            if let battery = device.battery {
                BatteryGauge(battery: battery)
                Text("Última lectura: \(battery.readAt, format: .relative(presentation: .named))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if battery.isRounded {
                    Text("Es aproximada: iOS se la da a las apps redondeada de 5 en 5.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if device.type == .corosWatch {
                let link = model.linkDescription(for: device)
                Label(link.text, systemImage: link.symbolName)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Porcentaje en grande, estado de carga y barra.
struct BatteryGauge: View {
    let battery: BatteryInfo

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(battery.percentage)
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
