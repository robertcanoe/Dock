import SwiftUI

/// Paleta y medidas del diseño Liquid Glass de Dock.
enum DockTheme {
    static let cardRadius: CGFloat = 24
    static let margin: CGFloat = 20
    static let spacing: CGFloat = 14

    static let success = Color(light: 0x14855A, dark: 0x5BE3B4)
    static let warning = Color(light: 0xB45F06, dark: 0xFFC06B)
    static let danger = Color(light: 0xC23B3B, dark: 0xFF8A8A)
    /// Punto de estado: más vivo que `success`, porque no lleva texto.
    static let online = Color(light: 0x1DB877, dark: 0x4FE3A5)
    static let offline = Color(light: 0xE8192C, dark: 0xFF4D55)
    static let connecting = Color(light: 0x8A94A6, dark: 0x9AA6BF)
    /// Luz encendida.
    static let lamp = Color(light: 0xC98500, dark: 0xFFD166)

    /// Líneas de una gráfica. Se distinguen entre sí también con daltonismo.
    static let firstSeries = Color(light: 0x256BE5, dark: 0x4F97F0)
    static let secondSeries = Color(light: 0xC2571A, dark: 0xDB7A38)

    /// Velo sobre el material: blanco en claro, azul marino en oscuro.
    static let cardTint = Color(light: 0xFFFFFF, dark: 0x0B1540, lightAlpha: 0.45, darkAlpha: 0.55)
    /// Velo que suaviza el fondo detrás de los formularios.
    static let backgroundVeil = Color(light: 0xFFFFFF, dark: 0x050A20, lightAlpha: 0.5, darkAlpha: 0.6)
    static let shadow = Color(light: 0x2A5EA8, dark: 0x000000, lightAlpha: 0.16, darkAlpha: 0.38)

    /// Borde fino que simula la luz sobre el canto del cristal.
    static var edge: LinearGradient {
        LinearGradient(
            colors: [
                Color(light: 0xFFFFFF, dark: 0xA9CBFF, lightAlpha: 0.95, darkAlpha: 0.42),
                Color(light: 0xFFFFFF, dark: 0x7FA8FF, lightAlpha: 0.35, darkAlpha: 0.08)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension Color {
    /// Color que cambia entre modo claro y oscuro, a partir de valores `0xRRGGBB`.
    init(light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(rgb: dark, alpha: darkAlpha)
                : UIColor(rgb: light, alpha: lightAlpha)
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt32, alpha: Double) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: alpha
        )
    }
}
