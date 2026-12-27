import SwiftUI

/// Render de un dispositivo, con una sombra suave que lo separa del cristal.
struct DeviceImage: View {
    let artwork: DeviceArtwork

    @Environment(\.colorScheme) private var colorScheme

    init(_ artwork: DeviceArtwork) {
        self.artwork = artwork
    }

    var body: some View {
        Image(artwork.assetName)
            .resizable()
            .scaledToFit()
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.22), radius: 7, y: 6)
            .accessibilityHidden(true)
    }
}

/// Imagen de un dispositivo al tamaño de una fila.
struct DeviceThumbnail: View {
    static let size = CGSize(width: 64, height: 56)

    let artwork: DeviceArtwork

    init(_ artwork: DeviceArtwork) {
        self.artwork = artwork
    }

    var body: some View {
        DeviceImage(artwork).frame(width: Self.size.width, height: Self.size.height)
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(), GridItem()], spacing: 24) {
        ForEach(DeviceArtwork.allCases, id: \.self) { DeviceImage($0).frame(height: 110) }
    }
    .padding()
    .background { DockBackground() }
}
