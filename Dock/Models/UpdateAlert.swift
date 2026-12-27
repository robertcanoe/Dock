import Foundation

/// Aviso de que ha salido una versión nueva para un dispositivo.
struct UpdateAlert: Hashable, Sendable {
    let deviceID: Device.ID
    let title: String
    let body: String
}

extension Device {
    /// Aviso que toca dar si, desde la comprobación anterior, ha salido una versión que este
    /// dispositivo no tiene. La primera comprobación no cuenta: no hay con qué comparar.
    func alert(since previous: UpdateInfo?) -> UpdateAlert? {
        guard let softwareName = type.softwareName,
              case .available(let version) = updateStatus,
              let latest = SemanticVersion(version),
              let known = previous.flatMap({ SemanticVersion($0.latestVersion) }),
              known < latest
        else { return nil }
        return UpdateAlert(
            deviceID: id,
            title: "\(softwareName) \(version) disponible",
            body: "Ya puedes actualizar «\(name)»."
        )
    }
}
