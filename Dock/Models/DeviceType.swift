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
    /// Antenas de Starlink.
    case starlink

    var id: Self { self }

    var title: String {
        switch self {
        case .iPhone: "iPhone"
        case .iPad: "iPad"
        case .corosWatch: "Reloj COROS"
        case .computer: "Ordenador"
        case .smartHome: "Smart Life"
        case .vacuum: "Robot aspirador"
        case .starlink: "Starlink"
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
        case .starlink: "antenna.radiowaves.left.and.right"
        }
    }

    /// Es de la casa: se ve en «Casa» y se añade desde Ajustes, no a mano.
    var isAtHome: Bool {
        switch self {
        case .smartHome, .vacuum, .starlink: true
        case .iPhone, .iPad, .corosWatch, .computer: false
        }
    }

    /// Software cuya versión se compara con la última publicada. `nil` si Dock no lo controla.
    var softwareName: String? {
        switch self {
        case .iPhone: "iOS"
        case .iPad: "iPadOS"
        case .corosWatch: "Firmware"
        case .computer, .smartHome, .vacuum, .starlink: nil
        }
    }
}
