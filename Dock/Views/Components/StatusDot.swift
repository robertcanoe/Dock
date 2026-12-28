import SwiftUI

/// Punto de estado: verde si el dispositivo está conectado, rojo si no responde y gris mientras se conecta.
struct StatusDot: View {
    let connection: DeviceConnection

    var body: some View {
        Circle()
            .fill(connection.tint)
            .overlay { Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5) }
            .frame(width: 10, height: 10)
            .background { if connection != .connecting { Halo(tint: connection.tint) } }
            .accessibilityElement()
            .accessibilityLabel(connection.title)
    }
}

/// El punto con su explicación: «Online», «Offline» o «Conectando».
struct ConnectionLabel: View {
    let connection: DeviceConnection

    var body: some View {
        HStack(spacing: 8) {
            StatusDot(connection: connection).accessibilityHidden(true)
            Text(connection.title)
        }
    }
}

/// Resplandor que hace que el punto se vea de un vistazo. En claro necesita más cuerpo que en oscuro.
private struct Halo: View {
    let tint: Color

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Circle()
            .fill(tint.opacity(colorScheme == .dark ? 0.55 : 0.7))
            .frame(width: 16, height: 16)
            .blur(radius: 3.5)
    }
}

extension DeviceConnection {
    var tint: Color {
        switch self {
        case .online: DockTheme.online
        case .offline: DockTheme.offline
        case .connecting: DockTheme.connecting
        }
    }

    /// Para un texto, que tiene que leerse bien: menos vivo que el del punto.
    var textTint: Color {
        switch self {
        case .online: DockTheme.success
        case .offline: DockTheme.danger
        case .connecting: .secondary
        }
    }
}

#Preview {
    HStack(spacing: 24) {
        ForEach([DeviceConnection.online, .offline, .connecting], id: \.self) { StatusDot(connection: $0) }
    }
    .padding(40)
    .background { DockBackground() }
}
