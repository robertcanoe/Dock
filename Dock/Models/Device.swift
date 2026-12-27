import Foundation

/// Dispositivo que aparece en la biblioteca.
struct Device: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let type: DeviceType
    var name: String
    /// Nombre comercial: «iPhone 15 Pro», «COROS PACE 3»…
    var modelName: String?
    /// Identificador de hardware de Apple: `iPhone16,1`, `iPad14,5`…
    var modelIdentifier: String?
    /// Versión de iOS, iPadOS o firmware que tiene instalada.
    var installedVersion: String?
    var battery: BatteryInfo?
    var update: UpdateInfo?
    /// Solo en relojes COROS.
    var coros: CorosConfiguration?
    /// Solo en ordenadores.
    var host: RemoteHost?
    /// Solo en aparatos de Smart Life.
    var home: SmartHomeState?
    /// Lo que ha elegido el usuario sobre los avisos de desconexión, si ha elegido algo.
    private var connectionAlerts: Bool?

    init(
        id: UUID = UUID(),
        type: DeviceType,
        name: String,
        modelName: String? = nil,
        modelIdentifier: String? = nil,
        installedVersion: String? = nil,
        battery: BatteryInfo? = nil,
        update: UpdateInfo? = nil,
        coros: CorosConfiguration? = nil,
        host: RemoteHost? = nil,
        home: SmartHomeState? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.modelName = modelName
        self.modelIdentifier = modelIdentifier
        self.installedVersion = installedVersion
        self.battery = battery
        self.update = update
        self.coros = coros
        self.host = host
        self.home = home
    }

    /// De dónde sale la última versión de este dispositivo, o `nil` si falta configurarlo.
    var updateSource: UpdateSource? {
        switch type {
        case .iPhone, .iPad: modelIdentifier.map(UpdateSource.apple)
        case .corosWatch: coros?.releaseNotesURL.map(UpdateSource.coros)
        case .computer, .smartHome: nil
        }
    }

    /// Estado de actualización, o `nil` si Dock no controla el software de este tipo de dispositivo.
    var updateStatus: UpdateStatus? {
        guard type.softwareName != nil else { return nil }
        guard installedVersion != nil, updateSource != nil else { return .notConfigured }
        return update?.status(installed: installedVersion) ?? .unknown
    }

    var hasPendingUpdate: Bool { updateStatus?.isAvailable == true }

    /// Se avisa si deja de comunicar con el wifi. De entrada, en todos los aparatos de casa.
    var wantsConnectionAlerts: Bool {
        get { type == .smartHome && connectionAlerts != false }
        set { connectionAlerts = newValue }
    }

    /// Versión nueva que el usuario puede dar por instalada de un toque. El iPhone y los relojes que
    /// publican la suya no lo necesitan: se ponen al día solos.
    var confirmableVersion: String? {
        guard type != .iPhone, coros?.reportedVersion == nil, case .available(let version) = updateStatus else { return nil }
        return version
    }

    /// Dispositivo vacío con el que empieza el formulario de «Añadir».
    static func draft(_ type: DeviceType) -> Device {
        Device(
            type: type,
            name: "",
            coros: type == .corosWatch ? CorosConfiguration() : nil,
            host: type == .computer ? RemoteHost() : nil
        )
    }

    /// Qué impide guardar el formulario, o `nil` si se puede guardar. Los datos que solo hacen falta
    /// para comprobar actualizaciones no cuentan: se pueden completar más tarde.
    var formIssue: String? {
        if type == .computer, host?.cleanedUp().endpoints.isEmpty != false {
            return "Escribe al menos una dirección válida."
        }
        if let url = coros?.customNotesURL, !url.isEmpty, CorosConfiguration.validNotesURL(url) == nil {
            return "La dirección del artículo tiene que ser https y de coros.com."
        }
        return nil
    }

    /// Limpia lo que se ha escrito a mano en el formulario: quita espacios, convierte los campos
    /// vacíos en `nil` y acepta la coma decimal en la versión («27,2»).
    func cleanedUp() -> Device {
        func trimmed(_ text: String?) -> String? {
            let text = text?.trimmingCharacters(in: .whitespacesAndNewlines)
            return text?.isEmpty == false ? text : nil
        }
        var device = self
        device.name = trimmed(name) ?? type.title
        device.modelName = trimmed(modelName)
        device.modelIdentifier = trimmed(modelIdentifier)
        device.installedVersion = trimmed(installedVersion)?.replacingOccurrences(of: ",", with: ".")
        device.coros?.customNotesURL = trimmed(coros?.customNotesURL)
        if type == .corosWatch { device.modelName = coros?.model.map { "COROS \($0.title)" } }
        if type == .computer {
            device.host = host?.cleanedUp()
            device.modelName = host?.kind.title
        }
        if type == .smartHome { device.modelName = home?.kind.title }
        return device
    }
}
