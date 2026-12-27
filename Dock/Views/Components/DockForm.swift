import SwiftUI

/// Formulario con filas de cristal sobre el fondo de Dock.
struct DockForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Group { content }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))
        }
        .scrollContentBackground(.hidden)
        .background { DockBackground() }
    }
}

extension Binding where Value == String? {
    /// Edita un texto opcional tratando `nil` como texto vacío.
    var orEmpty: Binding<String> {
        Binding<String>(get: { wrappedValue ?? "" }, set: { wrappedValue = $0 })
    }
}
