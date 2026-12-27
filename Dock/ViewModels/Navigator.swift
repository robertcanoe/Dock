import Foundation
import Observation

enum DockTab: String, CaseIterable, Identifiable {
    case library
    case nearby
    case updates

    var id: Self { self }

    var title: String {
        switch self {
        case .library: "Library"
        case .nearby: "Nearby"
        case .updates: "Updates"
        }
    }

    var symbolName: String {
        switch self {
        case .library: "square.grid.2x2.fill"
        case .nearby: "dot.radiowaves.left.and.right"
        case .updates: "arrow.down.circle.fill"
        }
    }
}

enum DockSheet: Identifiable, Hashable {
    case detail(Device.ID)
    case edit(Device.ID)
    /// Con un dispositivo, el formulario se abre ya relleno.
    case add(Device?)
    case settings

    var id: Self { self }
}

/// Pestaña visible, hoja modal abierta y búsqueda, compartidas por todas las pantallas.
@MainActor
@Observable
final class Navigator {
    var tab: DockTab = .library
    /// Dispositivos que se ven en `Library`.
    var filter: LibraryFilter = .all
    var sheet: DockSheet?
    /// Texto de la búsqueda en curso, o `nil` si no se está buscando.
    var query: String?
}
