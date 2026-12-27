import SwiftUI

/// Fondo de cintas de luz: cielo, hielo y lavanda en claro; azul noche y marino en oscuro. El
/// catálogo de recursos elige la imagen según el modo.
struct DockBackground: View {
    var body: some View {
        Color.clear
            .overlay {
                Image(.waves)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

#Preview("Claro") { DockBackground() }

#Preview("Oscuro") { DockBackground().preferredColorScheme(.dark) }
