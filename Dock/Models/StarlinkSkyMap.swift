import Foundation

/// Mapa del cielo que ve la antena, hecho con lo que ha ido recibiendo de cada dirección.
struct StarlinkSkyMap: Hashable, Sendable {
    /// Casillas de cada lado.
    let size: Int
    /// Por filas: de 0, tapado, a 1, despejado. Menos de 0 es que todavía no ha mirado ahí.
    let cells: [Float]
    /// Hacia dónde mira la antena, si el mapa está hecho desde ella: cuánto al este y cuánto al norte. Si no, el
    /// norte está arriba.
    private let front: SIMD2<Double>?

    init(size: Int, cells: [Float], heading: Double? = nil) {
        self.size = size
        self.cells = cells
        front = heading.map { SIMD2(sin($0 * .pi / 180), cos($0 * .pi / 180)) }
    }

    /// `nil` si no viene un mapa cuadrado y completo.
    init?(_ answer: ProtobufMessage, heading: Double?) {
        let cells = answer.decimals(3)
        guard let size = answer.integer(1), size > 1, answer.integer(2) == size, cells.count == size * size
        else { return nil }
        // El 2 es «visto desde la antena»: es lo que mandan las que se pueden mover, como la Mini.
        self.init(size: size, cells: cells, heading: answer.integer(6) == 2 ? heading ?? 0 : nil)
    }

    /// Cómo se ve el cielo en una dirección, o `nil` si no se sabe. El centro es justo encima y el borde, cerca del
    /// horizonte, está a 1.
    func clarity(east: Double, north: Double) -> Double? {
        guard east * east + north * north <= 1 else { return nil }
        var (right, up) = (east, north)
        if let front {
            // Visto desde la antena, lo que tiene delante queda abajo.
            right = east * front.y - north * front.x
            up = -(east * front.x + north * front.y)
        }
        let centre = Double(size - 1) / 2
        let (row, column) = (Int((centre - up * centre).rounded()), Int((centre + right * centre).rounded()))
        let value = cells[row * size + column]
        return value >= 0 ? min(1, Double(value)) : nil
    }
}
