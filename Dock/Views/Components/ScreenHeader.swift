import SwiftUI

/// Cabecera de pantalla: título grande, resumen y botones en una cápsula de cristal.
struct ScreenHeader<Actions: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(.largeTitle, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if Actions.self != EmptyView.self {
                HStack(spacing: 0) { actions }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 4)
                    .glassControl(in: Capsule())
            }
        }
        .padding(.top, 12)
    }
}

/// Botón de icono para la cápsula de la cabecera.
struct HeaderButton: View {
    let title: String
    let systemImage: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .opacity(isBusy ? 0 : 1)
                .overlay { if isBusy { ProgressView().controlSize(.small) } }
                .frame(width: 42, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(isBusy)
        .accessibilityLabel(title)
    }
}

/// Botón que se encoge ligeramente al pulsarlo.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
