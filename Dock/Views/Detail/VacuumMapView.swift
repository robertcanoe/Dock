import SwiftUI

/// Dibuja el mapa de un robot: las habitaciones, la base, el robot y su recorrido.
struct VacuumMapView: View {
    /// Alto máximo, para que una casa alargada no se coma la ficha.
    private static let maxHeight: CGFloat = 460

    let map: VacuumMap
    /// Las que resaltan sobre las demás. Si no hay ninguna, todas se ven igual.
    let highlighted: Set<VacuumMap.Room.ID>
    /// Qué hacer al tocar una habitación, o `nil` si ahora no se pueden elegir.
    var onTap: ((VacuumMap.Room.ID) -> Void)?

    private var ratio: CGFloat { CGFloat(map.width) / CGFloat(map.height) }

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / CGFloat(map.width)
            ZStack(alignment: .topLeading) {
                FloorPlan(map: map, highlighted: highlighted).equatable()
                route(scale: scale)
                ForEach(map.rooms) { room in
                    label(for: room, maxWidth: max(44, room.width * scale)).position(point(room.center, scale))
                }
                // Encima de los nombres, pero sin quitarles los toques.
                Group {
                    if let base = map.base { BaseMarker().position(point(base, scale)) }
                    if let robot = map.robot {
                        RobotMarker().position(point(robot, scale)).animation(.smooth(duration: 1), value: map.robot)
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                let position = VacuumMap.Position(x: location.x / scale, y: location.y / scale)
                if let room = map.room(at: position) { onTap?(room.id) }
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
        .frame(maxWidth: Self.maxHeight * ratio)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mapa de la casa")
    }

    private func point(_ position: VacuumMap.Position, _ scale: CGFloat) -> CGPoint {
        CGPoint(x: position.x * scale, y: position.y * scale)
    }

    private func route(scale: CGFloat) -> some View {
        Path { path in
            for stretch in map.path { path.addLines(stretch.map { point($0, scale) }) }
        }
        .stroke(.white, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        .shadow(color: .black.opacity(0.25), radius: 0.8)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func label(for room: VacuumMap.Room, maxWidth: CGFloat) -> some View {
        let isSelected = highlighted.contains(room.id)
        if let onTap {
            Button { onTap(room.id) } label: { RoomLabel(room: room, isSelected: isSelected, maxWidth: maxWidth) }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(room.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            RoomLabel(room: room, isSelected: isSelected, maxWidth: maxWidth)
        }
    }
}

/// Nombre de una habitación, encima de ella. No crece con la letra del iPhone: con la más grande no cabrían, y para eso
/// está la lista de debajo del mapa.
private struct RoomLabel: View {
    let room: VacuumMap.Room
    let isSelected: Bool
    let maxWidth: CGFloat

    var body: some View {
        ViewThatFits(in: .horizontal) {
            content(hasIcon: true)
            content(hasIcon: isSelected)
        }
        .frame(maxWidth: maxWidth)
        .fixedSize()
    }

    private func content(hasIcon: Bool) -> some View {
        HStack(spacing: 4) {
            if hasIcon { Image(systemName: isSelected ? "checkmark" : room.symbolName).font(.system(size: 9, weight: .bold)) }
            Text(room.name).font(.system(size: 11, weight: .semibold)).lineLimit(1).fixedSize()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.black.opacity(0.52)), in: Capsule())
    }
}

private struct BaseMarker: View {
    var body: some View {
        Image(systemName: "bolt.fill")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 18, height: 18)
            .background(DockTheme.success, in: Circle())
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .accessibilityLabel("Base")
    }
}

private struct RobotMarker: View {
    var body: some View {
        Circle()
            .fill(Color(white: 0.2))
            .frame(width: 18, height: 18)
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
            .overlay { Circle().fill(Color(white: 0.55)).frame(width: 6, height: 6) }
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
            .accessibilityLabel("Robot")
    }
}

// MARK: - Plano

/// Las casillas del mapa, de una en una. Solo se vuelve a dibujar si cambian ellas o lo que resalta.
private struct FloorPlan: View, Equatable {
    let map: VacuumMap
    let highlighted: Set<VacuumMap.Room.ID>

    @Environment(\.colorScheme) private var colorScheme

    nonisolated static func == (one: FloorPlan, other: FloorPlan) -> Bool {
        one.highlighted == other.highlighted && one.map.width == other.map.width && one.map.cells == other.map.cells
            && one.map.rooms.map(\.color) == other.map.rooms.map(\.color)
    }

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().interpolation(.none)
        }
    }

    /// Una imagen con un píxel por casilla, que al ampliarla queda nítida.
    private var image: CGImage? {
        let palette = palette
        var pixels = Data(capacity: map.cells.count * 4)
        for cell in map.cells { pixels.append(contentsOf: palette[Int(cell)]) }
        guard let provider = CGDataProvider(data: pixels as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGImage(
            width: map.width, height: map.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: map.width * 4,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }

    /// Color de cada valor de las casillas.
    private var palette: [[UInt8]] {
        let isDark = colorScheme == .dark
        let floors: [UInt32] = isDark ? [0x93792B, 0x2D6E98, 0x4A63A8, 0x54843F] : [0xF8DC7C, 0xB5E0FC, 0xA9C3F5, 0xB5D68C]
        var palette = Array(repeating: Self.bytes(0, opacity: 0), count: 256)
        for room in map.rooms {
            palette[room.id] = if highlighted.contains(room.id) {
                Self.bytes(isDark ? 0x2C63D6 : 0x7FB2FF, opacity: 1)
            } else {
                Self.bytes(floors[room.color % floors.count], opacity: highlighted.isEmpty ? 1 : 0.35)
            }
        }
        palette[Int(VacuumMap.floor)] = Self.bytes(isDark ? 0x5A6070 : 0xD9DCE3, opacity: 0.8)
        palette[Int(VacuumMap.wall)] = Self.bytes(isDark ? 0xC3C8D4 : 0x85888F, opacity: 0.9)
        return palette
    }

    /// Rojo, verde, azul y opacidad, como los quiere `CGImage`: con el color ya rebajado por la opacidad.
    private static func bytes(_ color: UInt32, opacity: Double) -> [UInt8] {
        [16, 8, 0].map { UInt8(Double(color >> $0 & 0xFF) * opacity) } + [UInt8(opacity * 255)]
    }
}

extension VacuumMap.Room {
    var symbolName: String { kind?.symbolName ?? "square.split.bottomrightquarter.fill" }
}

#Preview {
    if let map = try? VacuumMapDecoder.map(from: DemoData.vacuumMap) {
        VacuumMapView(map: map, highlighted: [3]) { _ in }.padding()
    }
}
