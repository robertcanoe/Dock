import SwiftUI

/// Cabecera de pantalla: ajustes a la izquierda, acciones en una cápsula de cristal a la derecha y el
/// título grande debajo.
struct ScreenHeader<Actions: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let actions: Actions

    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                HeaderButton(title: "Ajustes", systemImage: "gearshape") { navigator.sheet = .settings }
                    .buttonStyle(.plain)
                    .glassControl(in: Circle())
                Spacer()
                if Actions.self != EmptyView.self {
                    HStack(spacing: 2) { actions }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 4)
                        .glassControl(in: Capsule())
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(.largeTitle, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }
}

/// Botón de icono para la cabecera.
struct HeaderButton: View {
    let title: String
    let systemImage: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .opacity(isBusy ? 0 : 1)
                .overlay { if isBusy { ProgressView().controlSize(.small) } }
                .frame(width: 46, height: 46)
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
