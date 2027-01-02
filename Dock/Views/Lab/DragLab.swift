#if DEBUG
import SwiftUI

/// Banco de pruebas temporal, con `-dragLab YES`: qué combinación deja arrastrar una tarjeta que también tiene menú.
struct DragLab: View {
    @State private var lifted = "nada"
    @State private var entered = "nada"
    @State private var dropped = "nada"

    var body: some View {
        VStack(spacing: 6) {
            Text("cogido \(lifted) entra \(entered) soltado \(dropped)").accessibilityIdentifier("resultado")
            Button("Borrar") { (lifted, entered, dropped) = ("nada", "nada", "nada") }
            Text("Destino")
                .frame(width: 300, height: 90)
                .background(.green.opacity(0.3))
                .onDrop(of: [.plainText], delegate: drop)
            ScrollView {
                VStack(spacing: 6) {
                    tile("V1").onDrag { lift("V1") }
                    button("V2").onDrag { lift("V2") }
                    button("V3").contextMenu { Button("Opción") {} }.onDrag { lift("V3") }
                    button("V4").onDrag { lift("V4") }.contextMenu { Button("Opción") {} }
                    button("V5").contextMenu { Button("Opción") {} }.draggable(payload("V5"))
                    button("V6").draggable(payload("V6")).contextMenu { Button("Opción") {} }
                    tile("V7").onTapGesture {}.contextMenu { Button("Opción") {} }.onDrag { lift("V7") }
                    tile("V8").onTapGesture {}.onDrag { lift("V8") }.contextMenu { Button("Opción") {} }
                    ForEach(0..<30, id: \.self) { Text("Fila \($0)").frame(height: 40) }
                }
                .onDrop(of: [.plainText], delegate: drop)
            }
        }
    }

    private var drop: LabDrop {
        LabDrop { entered = lifted } onDrop: { dropped = lifted }
    }

    private func tile(_ name: String) -> some View {
        Text(name).frame(width: 300, height: 44).background(.blue.opacity(0.2)).contentShape(Rectangle())
    }

    private func button(_ name: String) -> some View {
        Button {} label: { tile(name) }.buttonStyle(PressableStyle())
    }

    private func lift(_ name: String) -> NSItemProvider {
        lifted = name
        return NSItemProvider(object: name as NSString)
    }

    private func payload(_ name: String) -> String {
        lifted = name
        return name
    }
}

private struct LabDrop: DropDelegate {
    let onEnter: () -> Void
    let onDrop: () -> Void

    func dropEntered(info: DropInfo) { onEnter() }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        onDrop()
        return true
    }
}
#endif
