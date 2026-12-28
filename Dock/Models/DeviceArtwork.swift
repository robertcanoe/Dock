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
    case bulbOn = "Artwork/BulbOn"
    case bulbOff = "Artwork/BulbOff"
    case airConditionerOn = "Artwork/AirConditionerOn"
    case airConditionerOff = "Artwork/AirConditionerOff"
    case chimeOn = "Artwork/ChimeOn"
    case chimeOff = "Artwork/ChimeOff"
    case robotOn = "Artwork/RobotOn"
    case robotOff = "Artwork/RobotOff"
    case starlink = "Artwork/Starlink"
    case starlinkMini = "Artwork/StarlinkMini"
    /// La Mini con un router mesh al lado.
    case starlinkMesh = "Artwork/StarlinkMesh"
    case starlinkMotorized = "Artwork/StarlinkMotorized"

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
        case .smartHome: home?.artwork ?? .chimeOff
        case .vacuum: vacuum?.isOnline == true ? .robotOn : .robotOff
        case .starlink: starlink?.model.artwork ?? .starlink
        }
    }

    /// En su ficha hay sitio para que una antena salga con su router.
    var scene: DeviceArtwork { artwork == .starlinkMini && starlink?.hasMesh == true ? .starlinkMesh : artwork }

    /// Sin modelo configurado se mira el nombre: «Mi iPad mini» ya dice cuál es.
    private var isMini: Bool {
        (modelName ?? name).localizedCaseInsensitiveContains("mini")
    }
}

extension SmartHomeState {
    var artwork: DeviceArtwork {
        let isWorking = isOnline && isOn == true
        return switch kind {
        case .light: isWorking ? .bulbOn : .bulbOff
        case .airConditioner: isWorking ? .airConditionerOn : .airConditionerOff
        case .doorbell, .other: isOnline ? .chimeOn : .chimeOff
        }
    }
}

extension StarlinkModel {
    var artwork: DeviceArtwork {
        switch self {
        case .standard, .performance, .unknown: .starlink
        case .mini: .starlinkMini
        case .motorized: .starlinkMotorized
        }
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
