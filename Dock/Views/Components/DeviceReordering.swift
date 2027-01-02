import SwiftUI

extension View {
    /// Deja cambiar de sitio un dispositivo arrastrándolo sobre otro, como los iconos de la pantalla de inicio.
    ///
    /// - Parameters:
    ///   - visible: los que se ven, en orden. Con un filtro puesto no están todos.
    ///   - dragged: el que se está arrastrando, compartido por todas las tarjetas.
    func reorderable(_ device: Device, among visible: [Device], dragged: Binding<Device.ID?>) -> some View {
        modifier(Reorderable(device: device, visible: visible, dragged: dragged))
    }

    /// Acepta que se suelte una tarjeta en el hueco entre dos. Va en la cuadrícula o en la lista.
    func reorderingArea(dragged: Binding<Device.ID?>) -> some View {
        onDrop(of: [.plainText], delegate: ReorderingDrop(dragged: dragged) { _ in })
    }
}

private struct Reorderable: ViewModifier {
    let device: Device
    let visible: [Device]
    @Binding var dragged: Device.ID?

    @Environment(DevicesViewModel.self) private var model

    func body(content: Content) -> some View {
        content
            .onDrag {
                dragged = device.id
                return NSItemProvider(object: device.name as NSString)
            }
            .onDrop(of: [.plainText], delegate: ReorderingDrop(dragged: $dragged) { move($0, to: device.id) })
            // VoiceOver no arrastra: mueve el dispositivo de uno en uno.
            .accessibilityActions {
                if let previous = neighbor(-1) { Button("Mover antes") { move(device.id, to: previous) } }
                if let next = neighbor(1) { Button("Mover después") { move(device.id, to: next) } }
            }
    }

    private func move(_ id: Device.ID, to target: Device.ID) {
        withAnimation(.snappy) { model.move(id, to: target) }
    }

    private func neighbor(_ offset: Int) -> Device.ID? {
        guard let index = visible.firstIndex(where: { $0.id == device.id }) else { return nil }
        return visible.indices.contains(index + offset) ? visible[index + offset].id : nil
    }
}

/// Las tarjetas se van apartando mientras se arrastra, así que al soltar ya está todo en su sitio.
private struct ReorderingDrop: DropDelegate {
    @Binding var dragged: Device.ID?
    let onEnter: (Device.ID) -> Void

    /// Lo que viene de otra app no se puede colocar.
    func validateDrop(info: DropInfo) -> Bool { dragged != nil }

    func dropEntered(info: DropInfo) {
        if let dragged { onEnter(dragged) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragged = nil
        return true
    }
}
