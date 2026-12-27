import SwiftUI

/// Punto verde si el dispositivo está conectado y rojo si no.
struct StatusDot: View {
    let isOnline: Bool

    var body: some View {
        let color = isOnline ? DockTheme.online : DockTheme.offline
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .shadow(color: color.opacity(0.8), radius: 3)
            .accessibilityElement()
            .accessibilityLabel(isOnline ? "Online" : "Offline")
    }
}

#Preview {
    HStack(spacing: 20) {
        StatusDot(isOnline: true)
        StatusDot(isOnline: false)
    }
    .padding()
}
