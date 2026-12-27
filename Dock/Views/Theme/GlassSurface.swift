import SwiftUI

extension View {
    /// Tarjeta de cristal: material translúcido, velo de color, canto luminoso y sombra suave.
    func glassCard(padding: CGFloat = 16, radius: CGFloat = DockTheme.cardRadius) -> some View {
        modifier(GlassCard(padding: padding, radius: radius))
    }

    /// Superficie de los controles flotantes: el Liquid Glass del sistema desde iOS 26 y material
    /// translúcido en versiones anteriores.
    @ViewBuilder
    func glassControl(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .overlay { shape.stroke(DockTheme.edge, lineWidth: 1) }
                .shadow(color: DockTheme.shadow, radius: 14, y: 8)
        }
    }
}

private struct GlassCard: ViewModifier {
    let padding: CGFloat
    let radius: CGFloat

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        content
            .padding(padding)
            .background {
                if reduceTransparency {
                    shape.fill(Color(light: 0xFFFFFF, dark: 0x14224A))
                } else {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(DockTheme.cardTint)
                }
            }
            .overlay { shape.strokeBorder(DockTheme.edge, lineWidth: 1).allowsHitTesting(false) }
            .background { shape.fill(DockTheme.shadow).blur(radius: 14).offset(y: 8).padding(6) }
    }
}
