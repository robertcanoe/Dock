import SwiftUI

/// Qué ve la antena al mirar arriba: el mapa del cielo, la señal y si apunta bien.
struct StarlinkSkySection: View {
    let status: StarlinkStatus
    let map: StarlinkSkyMap?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DetailSection(title: "Cielo", systemImage: "cloud.sun") {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
            layout {
                if let map { SkyMapView(map: map).frame(maxWidth: 176) }
                VStack(alignment: .leading, spacing: 14) { facts }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if map != nil { legend }
        }
    }

    @ViewBuilder
    private var facts: some View {
        if let obstruction = status.obstruction {
            Fact(
                title: Self.title(forObstruction: obstruction), detail: "\(obstruction.share()) tapado",
                systemImage: obstruction < 0.02 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                tint: obstruction < 0.02 ? DockTheme.success : DockTheme.warning
            )
        }
        if let signal = status.signal {
            Fact(
                title: signal.title, systemImage: "cellularbars",
                tint: signal == .good ? DockTheme.success : signal == .weak ? DockTheme.warning : DockTheme.danger
            )
        }
        if let misalignment = status.misalignment {
            let isAligned = misalignment < 5
            Fact(
                title: isAligned ? "Bien orientada" : "Mal orientada",
                detail: isAligned ? nil : "Se desvía \(Int(misalignment.rounded()))°",
                systemImage: "location.north.line.fill", tint: isAligned ? DockTheme.success : DockTheme.warning
            )
        }
        if let satellites = status.satellites, satellites > 0 {
            Fact(title: "\(satellites) satélites GPS", systemImage: "location.fill", tint: .secondary)
        }
    }

    private static func title(forObstruction obstruction: Double) -> String {
        switch obstruction {
        case ..<0.005: "Despejado"
        case ..<0.02: "Casi despejado"
        default: "Algo lo tapa"
        }
    }

    private var legend: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { keys }
            VStack(alignment: .leading, spacing: 4) { keys }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var keys: some View {
        key("Despejado", SkyMapView.clear)
        key("Tapado", SkyMapView.blocked)
        key("Sin mirar", Color.primary.opacity(0.16))
    }

    private func key(_ title: String, _ tint: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(tint).frame(width: 9, height: 9)
            Text(title).lineLimit(1)
        }
    }
}

private struct Fact: View {
    let title: String
    var detail: String?
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: systemImage)
                .font(.subheadline)
                .foregroundStyle(tint)
                .frame(minWidth: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold))
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// El cielo entero, con el norte arriba. El centro es lo que la antena tiene justo encima y el borde, el horizonte.
private struct SkyMapView: View {
    static let clear = Color(light: 0x5B9BF5, dark: 0x4F97F0)
    static let blocked = DockTheme.offline

    let map: StarlinkSkyMap

    @Environment(\.self) private var environment
    @State private var image: CGImage?

    private struct Drawing: Hashable {
        let map: StarlinkSkyMap
        let colorScheme: ColorScheme
    }

    var body: some View {
        VStack(spacing: 3) {
            Text("N")
            HStack(spacing: 5) {
                Text("O")
                sky
                Text("E")
            }
            Text("S")
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
        .accessibilityElement()
        .accessibilityLabel("Mapa del cielo que ve la antena")
        .task(id: Drawing(map: map, colorScheme: environment.colorScheme)) {
            image = Self.draw(
                map, clear: Self.clear.resolve(in: environment), blocked: Self.blocked.resolve(in: environment)
            )
        }
    }

    private var sky: some View {
        Circle()
            .fill(.primary.opacity(0.07))
            .overlay {
                if let image { Image(decorative: image, scale: 1).resizable().clipShape(Circle()) }
            }
            .overlay { Circle().strokeBorder(.primary.opacity(0.18), lineWidth: 1) }
            .overlay {
                // A media altura entre el horizonte y lo que hay encima.
                Circle().scale(0.5).stroke(.primary.opacity(0.14), lineWidth: 1)
            }
            .aspectRatio(1, contentMode: .fit)
    }

    private static func draw(_ map: StarlinkSkyMap, clear: Color.Resolved, blocked: Color.Resolved) -> CGImage? {
        let side = 240
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for row in 0..<side {
            let north = 1 - (Double(row) + 0.5) / Double(side) * 2
            for column in 0..<side {
                let east = (Double(column) + 0.5) / Double(side) * 2 - 1
                guard let clarity = map.clarity(east: east, north: north).map(Float.init) else { continue }
                func mixed(_ component: KeyPath<Color.Resolved, Float>) -> UInt8 {
                    let value = blocked[keyPath: component] * (1 - clarity) + clear[keyPath: component] * clarity
                    return UInt8(min(1, max(0, value)) * 255)
                }
                let index = (row * side + column) * 4
                pixels[index] = mixed(\.red)
                pixels[index + 1] = mixed(\.green)
                pixels[index + 2] = mixed(\.blue)
                pixels[index + 3] = 255
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}

private extension StarlinkStatus.Signal {
    var title: String {
        switch self {
        case .good: "Señal buena"
        case .weak: "Señal débil"
        case .missing: "Sin señal"
        }
    }
}

#Preview {
    StarlinkSkySection(status: DemoData.starlinkStatus(), map: DemoData.starlinkSkyMap())
        .padding()
        .background { DockBackground() }
}
