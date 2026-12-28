import SwiftUI

/// Haces de luz de una antena conectada: el que sube al satélite y, si se ve su router, el que los une.
struct StarlinkBeams: View {
    let artwork: DeviceArtwork
    /// Cuánto sube el primero por encima de la imagen, en alturas de esta.
    var reach = 0.3

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if let dish = artwork.dishCentre {
                let start = point(dish, in: size)
                let rise = start.y + size.height * reach
                beam(
                    from: start, to: CGPoint(x: start.x + rise * 0.33, y: start.y - rise),
                    stops: [(0, 0), (0.14, 1), (0.5, 0.85), (1, 0)]
                )
            }
            if artwork == .starlinkMesh {
                beam(
                    from: point(UnitPoint(x: 0.226, y: 0.745), in: size),
                    to: point(UnitPoint(x: 0.585, y: 0.69), in: size), stops: [(0, 0.5), (0.1, 1), (0.9, 1), (1, 0.5)]
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func point(_ unit: UnitPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: unit.x * size.width, y: unit.y * size.height)
    }

    /// Línea fina con resplandor. `stops` son su intensidad en cada tramo.
    private func beam(from start: CGPoint, to end: CGPoint, stops: [(location: Double, opacity: Double)]) -> some View {
        let length = hypot(end.x - start.x, end.y - start.y)
        func light(_ color: Color, thickness: CGFloat) -> some View {
            Capsule()
                .fill(LinearGradient(
                    stops: stops.map { Gradient.Stop(color: color.opacity($0.opacity), location: $0.location) },
                    startPoint: .leading, endPoint: .trailing
                ))
                .frame(width: length, height: thickness)
        }
        // Blanco sobre blanco no se vería: en claro, el haz es del color de la app.
        let isDark = colorScheme == .dark
        return light(isDark ? .white : .accentColor, thickness: 2.5)
            .background { light(.accentColor.opacity(isDark ? 0.9 : 0.55), thickness: 9).blur(radius: 5) }
            .rotationEffect(Angle(radians: atan2(end.y - start.y, end.x - start.x)))
            .position(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
    }
}

private extension DeviceArtwork {
    /// Centro de la cara de la antena, de donde sale el haz. Medido en cada render con `Art/starlink.py`.
    var dishCentre: UnitPoint? {
        switch self {
        case .starlink: UnitPoint(x: 0.5, y: 0.45)
        case .starlinkMini: UnitPoint(x: 0.513, y: 0.433)
        case .starlinkMesh: UnitPoint(x: 0.697, y: 0.445)
        case .starlinkMotorized: UnitPoint(x: 0.51, y: 0.27)
        default: nil
        }
    }
}

#Preview {
    VStack(spacing: 60) {
        ForEach([DeviceArtwork.starlinkMesh, .starlinkMini, .starlink, .starlinkMotorized], id: \.self) { artwork in
            Image(artwork.assetName).resizable().scaledToFit()
                .overlay { StarlinkBeams(artwork: artwork) }
                .frame(height: 110)
        }
    }
    .padding(60)
    .background { DockBackground() }
}
