import SwiftUI

/// Fondo degradado con luces suaves: cielo, hielo y lavanda en claro; azul noche y marino en oscuro.
/// Las luces dan al cristal de las tarjetas algo que difuminar.
struct DockBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(light: 0xCDE7FF, dark: 0x0B1A40),
                    Color(light: 0xF3F9FF, dark: 0x0A1D47),
                    Color(light: 0xE8E5FB, dark: 0x050A1C)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            glow(Color(light: 0x7FC1FF, dark: 0x2F6BFF, lightAlpha: 0.55, darkAlpha: 0.42), at: UnitPoint(x: 0.05, y: 0.08))
            glow(Color(light: 0xC6BEFF, dark: 0x5B4BE0, lightAlpha: 0.45, darkAlpha: 0.24), at: UnitPoint(x: 1, y: 0.42))
            glow(Color(light: 0x9BD6FF, dark: 0x0F78B8, lightAlpha: 0.45, darkAlpha: 0.34), at: UnitPoint(x: 0.15, y: 0.95))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func glow(_ color: Color, at center: UnitPoint) -> some View {
        RadialGradient(colors: [color, color.opacity(0)], center: center, startRadius: 0, endRadius: 380)
    }
}

#Preview("Claro") { DockBackground() }

#Preview("Oscuro") { DockBackground().preferredColorScheme(.dark) }
