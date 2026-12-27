import Foundation

/// Imagen que representa a un dispositivo en la app. Son renders propios hechos con Blender; las
/// escenas están en la carpeta `Art`.
enum DeviceArtwork: String, CaseIterable, Sendable {
    case iPhone = "Artwork/iPhone"
    case iPadMini = "Artwork/iPadMini"
    case iPad = "Artwork/iPad"
    case corosWatch = "Artwork/CorosWatch"
    case laptop = "Artwork/Laptop"
    case windowsPC = "Artwork/WindowsPC"
    case linuxPC = "Artwork/LinuxPC"
    case raspberryPi = "Artwork/RaspberryPi"

    /// Nombre en el catálogo de recursos.
    var assetName: String { rawValue }
}

extension Device {
    var artwork: DeviceArtwork {
        switch type {
        case .iPhone: .iPhone
        case .iPad: isMini ? .iPadMini : .iPad
        case .corosWatch: .corosWatch
        case .computer: host?.kind.artwork ?? .laptop
        }
    }

    /// Sin modelo configurado se mira el nombre: «Mi iPad mini» ya dice cuál es.
    private var isMini: Bool {
        (modelName ?? name).localizedCaseInsensitiveContains("mini")
    }
}

extension RemoteHost.Kind {
    var artwork: DeviceArtwork {
        switch self {
        case .mac: .laptop
        case .windows: .windowsPC
        case .linux: .linuxPC
        case .raspberryPi: .raspberryPi
        }
    }
}
