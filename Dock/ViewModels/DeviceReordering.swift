import Foundation
import Observation

/// La tarjeta que se está cambiando de sitio: cuál es, por dónde va y qué hueco le toca.
///
/// Las medidas están en las coordenadas de la cuadrícula o de la lista, que no cambian al deslizar la página.
@MainActor
@Observable
final class DeviceReordering {
    /// La que se ha levantado. Sigue puesta hasta que llega a su hueco.
    private(set) var dragged: Device.ID?
    /// Su centro, que va con el dedo.
    private(set) var position = CGPoint.zero
    private(set) var size = CGSize.zero
    /// Ya se ha soltado y va hacia su hueco.
    private(set) var isLanding = false

    /// Del dedo al centro de la tarjeta.
    private var grip = CGSize.zero

    func lift(_ id: Device.ID, from frame: CGRect, at point: CGPoint) {
        dragged = id
        isLanding = false
        size = frame.size
        position = CGPoint(x: frame.midX, y: frame.midY)
        grip = CGSize(width: frame.midX - point.x, height: frame.midY - point.y)
    }

    func drag(to point: CGPoint) {
        guard dragged != nil, !isLanding else { return }
        position = CGPoint(x: point.x + grip.width, y: point.y + grip.height)
    }

    /// Suelta la tarjeta, que va hasta su hueco.
    func land(in frame: CGRect?) {
        guard dragged != nil else { return }
        isLanding = true
        if let frame { position = CGPoint(x: frame.midX, y: frame.midY) }
    }

    /// La tarjeta ya está en su sitio.
    func finish() {
        dragged = nil
        isLanding = false
    }

    // MARK: - Huecos

    /// Cuánto más cerca tiene que estar otro hueco para cambiar. Sin este margen, a medio camino las tarjetas bailarían.
    private static let margin: CGFloat = 10

    /// El dispositivo que ocupa el hueco más cercano a la tarjeta, o `nil` si ya es el suyo.
    ///
    /// - Parameters:
    ///   - order: los que hay, en orden.
    ///   - frames: dónde está cada tarjeta. Las que quedan lejos de la pantalla no existen todavía.
    func neighbor(in order: [Device.ID], frames: [Device.ID: CGRect]) -> Device.ID? {
        let seen = order.filter { frames[$0] != nil }
        guard let dragged, !isLanding, let current = seen.firstIndex(of: dragged) else { return nil }
        // Las medidas llegan un poco después de mover las tarjetas, así que no se mira de quién era cada una: los huecos
        // son siempre los mismos, de izquierda a derecha y de arriba abajo.
        let slots = seen.compactMap { frames[$0] }.sorted { one, other in
            let isSameRow = abs(one.midY - other.midY) < min(one.height, other.height) / 2
            return isSameRow ? one.midX < other.midX : one.midY < other.midY
        }
        let distances = slots.map { hypot($0.midX - position.x, $0.midY - position.y) }
        guard let nearest = distances.indices.min(by: { distances[$0] < distances[$1] }),
              distances[nearest] + Self.margin < distances[current]
        else { return nil }
        return seen[nearest]
    }

    // MARK: - Bordes

    /// A qué velocidad corre la página con el dedo cerca de un borde, en puntos por segundo. Hacia arriba es negativa.
    nonisolated static func scrollSpeed(at y: CGFloat, top: CGFloat, bottom: CGFloat) -> CGFloat {
        let reach: CGFloat = 90
        let fastest: CGFloat = 900
        let down = (y - (bottom - reach)) / reach
        let up = (top + reach - y) / reach
        return (min(max(down, 0), 1) - min(max(up, 0), 1)) * fastest
    }
}
