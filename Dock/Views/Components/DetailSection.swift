import SwiftUI

/// Bloque de la ficha: título con icono y contenido sobre una tarjeta de cristal.
struct DetailSection<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 18)
    }
}

/// Botón ancho para una acción rápida.
struct QuickActionButton: View {
    let title: String
    let systemImage: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .opacity(isBusy ? 0 : 1)
                    .overlay { if isBusy { ProgressView().controlSize(.small) } }
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                Color.accentColor.opacity(0.13),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
        .buttonStyle(PressableStyle())
        .disabled(isBusy)
    }
}
