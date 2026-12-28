import SwiftUI

/// Render de un dispositivo, con una sombra suave que lo separa del cristal.
struct DeviceImage: View {
    let artwork: DeviceArtwork
    /// Luz que da, si es una bombilla encendida.
    private var light: LightColor?
    /// La luz es de color y no blanca.
    private var isTinted = false
    /// Cuánto sube el haz de una antena conectada, si lo es.
    private var beamReach: Double?

    @Environment(\.colorScheme) private var colorScheme

    init(_ artwork: DeviceArtwork) {
        self.artwork = artwork
    }

    /// `isScene` es para la ficha, donde hay sitio para más.
    init(_ device: Device, isConnected: Bool = false, isScene: Bool = false) {
        artwork = isScene ? device.scene : device.artwork
        light = device.home?.light
        isTinted = device.home?.color != nil
        if isConnected, device.type == .starlink { beamReach = isScene ? 0.8 : 0.3 }
    }

    var body: some View {
        image
            .overlay { if let light, isTinted { TintedGlobe(light: light) { image } } }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.22), radius: 7, y: 6)
            // Después de la sombra, para que no los oscurezca.
            .background { if let light { Glow(light: light) } }
            .overlay { if let beamReach { StarlinkBeams(artwork: artwork, reach: beamReach) } }
            .accessibilityHidden(true)
    }

    private var image: some View {
        Image(artwork.assetName)
            .resizable()
            .scaledToFit()
    }
}

/// Tiñe el globo de la bombilla con el color que da. El casquillo se queda como está.
private struct TintedGlobe<Content: View>: View {
    let light: LightColor
    @ViewBuilder let content: Content

    /// Parte de la altura del render que ocupa el globo.
    private let globe = 0.531

    var body: some View {
        content
            .colorMultiply(Color(LightColor(hue: light.hue, saturation: light.saturation * 0.8, brightness: 1)))
            .mask {
                GeometryReader { proxy in
                    Rectangle().frame(height: proxy.size.height * globe)
                }
            }
    }
}

/// Resplandor alrededor del globo, más intenso cuanto más brilla.
private struct Glow: View {
    let light: LightColor

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let diameter = proxy.size.width * 1.9
            let strength = (colorScheme == .dark ? 0.35 : 0.45) + 0.4 * light.brightness
            Circle()
                .fill(RadialGradient(
                    colors: [color.opacity(strength), color.opacity(strength * 0.45), color.opacity(0)],
                    center: .center,
                    startRadius: diameter * 0.2,
                    endRadius: diameter * 0.5
                ))
                .frame(width: diameter, height: diameter)
                // Centro del globo en el render.
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.294)
        }
    }

    private var color: Color {
        Color(LightColor(hue: light.hue, saturation: max(light.saturation, 0.5), brightness: 1))
    }
}

extension Color {
    init(_ light: LightColor) {
        self.init(hue: light.hue / 360, saturation: light.saturation, brightness: light.brightness)
    }
}

/// Imagen de un dispositivo al tamaño de una fila.
struct DeviceThumbnail: View {
    static let size = CGSize(width: 64, height: 56)

    private let image: DeviceImage

    init(_ artwork: DeviceArtwork) {
        image = DeviceImage(artwork)
    }

    init(_ device: Device) {
        image = DeviceImage(device)
    }

    var body: some View {
        image.frame(width: Self.size.width, height: Self.size.height)
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(), GridItem()], spacing: 24) {
        ForEach(DeviceArtwork.allCases, id: \.self) { DeviceImage($0).frame(height: 110) }
        ForEach(DemoData.smartHome()) { DeviceImage($0).frame(height: 110) }
    }
    .padding()
    .background { DockBackground() }
}
