import Foundation

/// Familias de dispositivos que Dock sabe monitorizar.
enum DeviceType: String, Codable, CaseIterable, Identifiable, Sendable {
    case iPhone
    case iPad
    case corosWatch
    case computer

    var id: Self { self }

    var title: String {
        switch self {
        case .iPhone: "iPhone"
        case .iPad: "iPad"
        case .corosWatch: "Reloj COROS"
        case .computer: "Ordenador"
        }
    }

    var symbolName: String {
        switch self {
        case .iPhone: "iphone"
        case .iPad: "ipad"
        case .corosWatch: "watch.analog"
        case .computer: "desktopcomputer"
        }
    }

    /// Software cuya versión se compara con la última publicada. `nil` si Dock no lo controla.
    var softwareName: String? {
        switch self {
        case .iPhone: "iOS"
        case .iPad: "iPadOS"
        case .corosWatch: "Firmware"
        case .computer: nil
        }
    }
}
