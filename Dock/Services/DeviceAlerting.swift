import Foundation

enum AlertPermission: Sendable {
    /// Todavía no se ha preguntado.
    case notDetermined
    case granted
    case denied
}

/// Notificaciones de versiones nuevas y de aparatos desconectados, y comprobaciones con la app cerrada.
@MainActor
protocol DeviceAlerting: AnyObject {
    var permission: AlertPermission { get }

    /// Vuelve a consultar el permiso, que se puede cambiar en los Ajustes de iOS.
    func refreshPermission() async
    /// Pregunta al usuario si quiere avisos. iOS solo lo pregunta una vez.
    func requestPermission() async
    func send(_ alert: DeviceAlert) async
    /// Pide a iOS que despierte la app para la próxima comprobación, no antes de esa hora.
    func scheduleCheck(at date: Date)
}

/// Cuándo volver a mirar los dispositivos con la app cerrada.
enum CheckSchedule {
    /// Tiene que coincidir con el de `Info.plist`.
    static let taskIdentifier = "com.robertcanoe.Dock.updates"

    /// Dentro de cuatro horas, o de una si hay que vigilar la conexión de los aparatos de casa. Si llegan
    /// antes, a las 10:05 de California: Apple suele publicar a las 10:00. Es solo una petición, porque iOS
    /// la retrasa según la batería y lo que se use la app.
    static func nextCheck(after now: Date, watchingHome: Bool) -> Date {
        let later = now.addingTimeInterval((watchingHome ? 1 : 4) * 3600)
        var california = Calendar(identifier: .gregorian)
        california.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
        let release = california.nextDate(
            after: now, matching: DateComponents(hour: 10, minute: 5), matchingPolicy: .nextTime
        )
        return min(later, release ?? later)
    }
}
