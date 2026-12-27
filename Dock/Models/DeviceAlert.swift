import Foundation

/// Notificación sobre uno o varios dispositivos.
struct DeviceAlert: Identifiable, Hashable, Sendable {
    /// Un aviso sustituye al anterior que tuviera su mismo identificador.
    let id: String
    let title: String
    let body: String
}

extension Device {
    /// Aviso que toca dar si, desde la comprobación anterior, ha salido una versión que este
    /// dispositivo no tiene. La primera comprobación no cuenta: no hay con qué comparar.
    func updateAlert(since previous: UpdateInfo?) -> DeviceAlert? {
        guard let softwareName = type.softwareName,
              case .available(let version) = updateStatus,
              let latest = SemanticVersion(version),
              let known = previous.flatMap({ SemanticVersion($0.latestVersion) }),
              known < latest
        else { return nil }
        return DeviceAlert(
            id: id.uuidString,
            title: "\(softwareName) \(version) disponible",
            body: "Ya puedes actualizar «\(name)»."
        )
    }
}

extension [Device] {
    /// Aviso que toca dar si, desde la lectura anterior, han dejado de comunicar aparatos de casa. Los que
    /// ya estaban desconectados no se repiten, y si caen varios a la vez van en un solo aviso.
    func disconnectionAlert(since previous: [Device]) -> DeviceAlert? {
        let wasOnline = Set(previous.filter { $0.home?.isOnline == true }.map(\.id))
        let lost = filter { $0.home?.isOnline == false && $0.wantsConnectionAlerts && wasOnline.contains($0.id) }
        guard let first = lost.first else { return nil }
        guard lost.count > 1 else {
            return DeviceAlert(
                id: "offline-\(first.id)",
                title: "\(first.name) no comunica con el wifi",
                body: "Comprueba que tiene corriente y que le llega la señal."
            )
        }
        guard contains(where: { $0.home?.isOnline == true }) else {
            return DeviceAlert(
                id: "offline",
                title: "Casa se ha quedado sin conexión",
                body: "No responde ningún aparato. Puede ser el router o que se haya ido la luz."
            )
        }
        return DeviceAlert(
            id: "offline",
            title: "\(lost.count) aparatos no comunican con el wifi",
            body: lost.map(\.name).joined(separator: ", ")
        )
    }
}
