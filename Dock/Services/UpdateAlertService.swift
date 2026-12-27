import BackgroundTasks
import Observation
import UserNotifications

/// Avisos con las notificaciones locales de iOS, sin servidores de por medio.
@MainActor
@Observable
final class UpdateAlertService: UpdateAlerting {
    private(set) var permission: AlertPermission = .notDetermined

    func refreshPermission() async {
        let status = await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
        permission = switch status {
        case .notDetermined: .notDetermined
        case .authorized, .provisional, .ephemeral: .granted
        case .denied: .denied
        @unknown default: .denied
        }
    }

    func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshPermission()
    }

    func send(_ alert: UpdateAlert) async {
        guard permission == .granted else { return }
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        // Con el dispositivo como identificador, una versión más nueva sustituye al aviso anterior.
        let request = UNNotificationRequest(identifier: alert.deviceID.uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    func scheduleNextCheck() {
        guard permission == .granted else { return }
        let request = BGAppRefreshTaskRequest(identifier: UpdateSchedule.taskIdentifier)
        request.earliestBeginDate = UpdateSchedule.nextCheck(after: .now)
        // Falla en el simulador y si el usuario ha desactivado la actualización en segundo plano.
        try? BGTaskScheduler.shared.submit(request)
    }
}
