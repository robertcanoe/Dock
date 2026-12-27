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

    init(
        id: UUID = UUID(),
        type: DeviceType,
        name: String,
        modelName: String? = nil,
        modelIdentifier: String? = nil,
        installedVersion: String? = nil,
        battery: BatteryInfo? = nil,
        update: UpdateInfo? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.modelName = modelName
        self.modelIdentifier = modelIdentifier
        self.installedVersion = installedVersion
        self.battery = battery
        self.update = update
    }

    /// Estado de actualización, o `nil` si Dock no controla el software de este tipo de dispositivo.
    var updateStatus: UpdateStatus? {
        guard type.softwareName != nil else { return nil }
        guard installedVersion != nil, type != .iPad || modelIdentifier != nil else { return .notConfigured }
        return update?.status(installed: installedVersion) ?? .unknown
    }

    var hasPendingUpdate: Bool { updateStatus?.isAvailable == true }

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
        return device
    }
}
