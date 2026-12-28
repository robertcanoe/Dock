import Foundation

/// Qué dispositivos se enseñan en `Library`.
enum LibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case personal
    case home

    var id: Self { self }

    var title: String {
        switch self {
        case .all: "Todos"
        case .personal: "Personal"
        case .home: "Casa"
        }
    }

    func includes(_ device: Device) -> Bool {
        switch self {
        case .all: true
        case .personal: !device.type.isFromAccount
        case .home: device.type.isFromAccount
        }
    }
}
