import SwiftUI

/// Formulario con filas de cristal sobre el fondo de Dock.
struct DockForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Group { content }
                .listRowBackground(GlassRowBackground())
        }
        .scrollContentBackground(.hidden)
        .background { DockBackground(isDimmed: true) }
    }
}

/// Fondo de una fila de formulario o lista, a juego con las tarjetas.
struct GlassRowBackground: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Rectangle().fill(DockTheme.cardTint)
        }
    }
}

extension Binding where Value == String? {
    /// Edita un texto opcional tratando `nil` como texto vacío.
    var orEmpty: Binding<String> {
        Binding<String>(get: { wrappedValue ?? "" }, set: { wrappedValue = $0 })
    }
}
