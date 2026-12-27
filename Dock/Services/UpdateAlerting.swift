import Foundation

enum AlertPermission: Sendable {
    /// Todavía no se ha preguntado.
    case notDetermined
    case granted
    case denied
}

/// Notificaciones de versiones nuevas y comprobaciones con la app cerrada.
@MainActor
protocol UpdateAlerting: AnyObject {
    var permission: AlertPermission { get }

    /// Vuelve a consultar el permiso, que se puede cambiar en los Ajustes de iOS.
    func refreshPermission() async
    /// Pregunta al usuario si quiere avisos. iOS solo lo pregunta una vez.
    func requestPermission() async
    func send(_ alert: UpdateAlert) async
    /// Pide a iOS que despierte la app para la próxima comprobación.
    func scheduleNextCheck()
}

/// Cuándo volver a mirar si hay versiones nuevas con la app cerrada.
enum UpdateSchedule {
    /// Tiene que coincidir con el de `Info.plist`.
    static let taskIdentifier = "com.robertcanoe.Dock.updates"

    /// Dentro de cuatro horas o, si llega antes, a las 10:05 de California: Apple suele publicar a las
    /// 10:00. Es solo una petición, porque iOS la retrasa según la batería y lo que se use la app.
    static func nextCheck(after now: Date) -> Date {
        let later = now.addingTimeInterval(4 * 3600)
        var california = Calendar(identifier: .gregorian)
        california.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
        let release = california.nextDate(
            after: now, matching: DateComponents(hour: 10, minute: 5), matchingPolicy: .nextTime
        )
        return min(later, release ?? later)
    }
}
