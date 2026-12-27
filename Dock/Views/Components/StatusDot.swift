import SwiftUI

/// Punto verde si el dispositivo está al alcance y gris si no.
struct StatusDot: View {
    let isOnline: Bool

    var body: some View {
        Circle()
            .fill(isOnline ? DockTheme.online : Color.secondary.opacity(0.6))
            .frame(width: 9, height: 9)
            .shadow(color: isOnline ? DockTheme.online.opacity(0.8) : .clear, radius: 3)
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
