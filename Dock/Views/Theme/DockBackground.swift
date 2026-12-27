import SwiftUI

/// Fondo de cintas de luz: cielo, hielo y lavanda en claro; azul noche y marino en oscuro. El
/// catálogo de recursos elige la imagen según el modo.
struct DockBackground: View {
    /// Atenúa las cintas donde hay texto directamente encima, como en los formularios.
    var isDimmed = false

    var body: some View {
        Color.clear
            .overlay {
                Image(.waves)
                    .resizable()
                    .scaledToFill()
            }
            .overlay { if isDimmed { DockTheme.backgroundVeil } }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

#Preview("Claro") { DockBackground() }

#Preview("Oscuro") { DockBackground().preferredColorScheme(.dark) }

#Preview("Atenuado") { DockBackground(isDimmed: true) }
