import SwiftUI

/// Tarjeta que explica por qué no hay nada que mostrar y, si se puede, ofrece cómo resolverlo.
struct NoticeCard: View {
    let title: String
    let message: String
    let systemImage: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 24)
    }
}

#Preview {
    NoticeCard(
        title: "Encuentra tu reloj",
        message: "Dock lee la batería de tu COROS por Bluetooth.",
        systemImage: "watch.analog",
        actionTitle: "Buscar relojes"
    )
    .padding()
    .background { DockBackground() }
}
