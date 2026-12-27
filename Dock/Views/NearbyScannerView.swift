import SwiftUI

/// Pestaña `Nearby`. El escáner de Bluetooth y red local se añade en las fases 4 y 5.
struct NearbyScannerView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                ScreenHeader(title: "Nearby", subtitle: "Relojes y equipos cercanos") {}
                ContentUnavailableView(
                    "Nada cerca todavía",
                    systemImage: "dot.radiowaves.left.and.right",
                    description: Text("Aquí aparecerán los relojes COROS y los equipos de tu red.")
                )
            }
            .padding(.horizontal, DockTheme.margin)
        }
    }
}

#Preview {
    NearbyScannerView().background { DockBackground() }
}
