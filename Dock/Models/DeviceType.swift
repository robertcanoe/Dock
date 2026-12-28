import Foundation

/// Familias de dispositivos que Dock sabe monitorizar.
enum DeviceType: String, Codable, CaseIterable, Identifiable, Sendable {
    case iPhone
    case iPad
    case corosWatch
    case computer
    /// Luces, aires y demás aparatos de la cuenta de Smart Life.
    case smartHome
    /// Robots aspiradores de la cuenta de Dreamehome.
    case vacuum

    var id: Self { self }

    var title: String {
        switch self {
        case .iPhone: "iPhone"
        case .iPad: "iPad"
        case .corosWatch: "Reloj COROS"
        case .computer: "Ordenador"
        case .smartHome: "Smart Life"
        case .vacuum: "Robot aspirador"
        }
    }

    var symbolName: String {
        switch self {
        case .iPhone: "iphone"
        case .iPad: "ipad"
        case .corosWatch: "watch.analog"
        case .computer: "desktopcomputer"
        case .smartHome: "house"
        // El símbolo del robot es de iOS 18.4.
        case .vacuum: if #available(iOS 18.4, *) { "robotic.vacuum" } else { "house" }
        }
    }

    /// Está en casa y llega con una cuenta: no se añade a mano.
    var isFromAccount: Bool { self == .smartHome || self == .vacuum }

    /// Software cuya versión se compara con la última publicada. `nil` si Dock no lo controla.
    var softwareName: String? {
        switch self {
        case .iPhone: "iOS"
        case .iPad: "iPadOS"
        case .corosWatch: "Firmware"
        case .computer, .smartHome, .vacuum: nil
        }
    }
}
