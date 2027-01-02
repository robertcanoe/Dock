import Foundation
import Testing
@testable import Dock

@MainActor
struct DeviceReorderingTests {
    /// Siete tarjetas de 160 × 200 en dos columnas, con 16 entre ellas.
    private let order = (0..<7).map { _ in UUID() }
    private let reordering = DeviceReordering()

    private func slot(_ index: Int) -> CGRect {
        CGRect(x: CGFloat(index % 2) * 176, y: CGFloat(index / 2) * 216, width: 160, height: 200)
    }

    private func center(_ index: Int) -> CGPoint { CGPoint(x: slot(index).midX, y: slot(index).midY) }

    private func frames(_ order: [UUID]) -> [UUID: CGRect] {
        Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, slot($0)) })
    }

    private func moved(_ from: Int, to target: Int) -> [UUID] {
        var moved = order
        moved.insert(moved.remove(at: from), at: target)
        return moved
    }

    /// Se coge por una esquina y sigue bajo el dedo por la misma esquina.
    @Test func cardFollowsTheFinger() {
        reordering.lift(order[0], from: slot(0), at: CGPoint(x: 10, y: 20))
        #expect(reordering.dragged == order[0])
        #expect(reordering.size == slot(0).size)
        #expect(reordering.position == center(0))
        reordering.drag(to: CGPoint(x: 40, y: 70))
        #expect(reordering.position == CGPoint(x: 110, y: 150))
    }

    @Test(arguments: 1..<7)
    func takesTheNearestPlace(target: Int) {
        reordering.lift(order[0], from: slot(0), at: center(0))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == nil)
        reordering.drag(to: center(target))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == order[target])
    }

    /// Las medidas de las tarjetas llegan un poco después de moverlas: mientras tanto no tienen que volver a su sitio.
    @Test func lateFramesDoNotMoveItBack() {
        reordering.lift(order[1], from: slot(1), at: center(1))
        reordering.drag(to: center(4))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == order[4])
        let reordered = moved(1, to: 4)
        #expect(reordering.neighbor(in: reordered, frames: frames(order)) == nil)
        #expect(reordering.neighbor(in: reordered, frames: frames(reordered)) == nil)
    }

    /// Justo entre dos huecos no baila de uno a otro.
    @Test func halfwayDoesNotFlicker() {
        reordering.lift(order[0], from: slot(0), at: center(0))
        reordering.drag(to: CGPoint(x: center(0).x + 90, y: center(0).y))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == nil)
        reordering.drag(to: CGPoint(x: center(0).x + 100, y: center(0).y))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == order[1])
        let reordered = moved(0, to: 1)
        reordering.drag(to: CGPoint(x: center(0).x + 86, y: center(0).y))
        #expect(reordering.neighbor(in: reordered, frames: frames(reordered)) == nil)
    }

    /// Con la página a medias, las primeras tarjetas ya no existen y las últimas todavía no.
    @Test func onlyVisibleCardsCount() {
        let visible = frames(order).filter { [2, 3, 4, 5].contains(order.firstIndex(of: $0.key)) }
        reordering.lift(order[4], from: slot(4), at: center(4))
        reordering.drag(to: center(3))
        #expect(reordering.neighbor(in: order, frames: visible) == order[3])
        // Más arriba de la primera que se ve, le toca la primera que se ve.
        reordering.drag(to: CGPoint(x: center(0).x, y: center(0).y - 500))
        #expect(reordering.neighbor(in: order, frames: visible) == order[2])
    }

    /// Dos tarjetas de la misma fila con un punto de diferencia de alto siguen siendo de la misma fila.
    @Test func rowsMayDifferInHeight() {
        var uneven = frames(order)
        uneven[order[1]] = slot(1).insetBy(dx: 0, dy: -0.7).offsetBy(dx: 0, dy: -0.3)
        reordering.lift(order[2], from: slot(2), at: center(2))
        reordering.drag(to: center(1))
        #expect(reordering.neighbor(in: order, frames: uneven) == order[1])
    }

    @Test func landsInItsPlaceAndFinishes() {
        reordering.lift(order[0], from: slot(0), at: center(0))
        reordering.drag(to: CGPoint(x: 300, y: 300))
        reordering.land(in: slot(3))
        #expect(reordering.isLanding)
        #expect(reordering.position == center(3))
        // Ya se ha soltado: ni sigue al dedo ni cambia de hueco.
        reordering.drag(to: center(6))
        #expect(reordering.position == center(3))
        #expect(reordering.neighbor(in: order, frames: frames(order)) == nil)
        reordering.finish()
        #expect(reordering.dragged == nil)
        #expect(!reordering.isLanding)
    }

    /// Nada en el medio, más deprisa cuanto más cerca del borde y sin pasarse fuera de la pantalla.
    @Test func pageRunsNearTheEdges() {
        func speed(_ y: CGFloat) -> CGFloat { DeviceReordering.scrollSpeed(at: y, top: 100, bottom: 800) }
        #expect(speed(450) == 0)
        #expect(speed(191) == 0)
        #expect(speed(709) == 0)
        #expect(speed(755) == 450)
        #expect(speed(145) == -450)
        #expect(speed(800) == 900)
        #expect(speed(2000) == 900)
        #expect(speed(-50) == -900)
    }
}
