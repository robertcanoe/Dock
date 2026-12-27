import BackgroundTasks
import Observation
import UserNotifications

/// Avisos con las notificaciones locales de iOS, sin servidores de por medio.
@MainActor
@Observable
final class DeviceAlertService: DeviceAlerting {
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

    func send(_ alert: DeviceAlert) async {
        guard permission == .granted else { return }
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        let request = UNNotificationRequest(identifier: alert.id, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    func scheduleCheck(at date: Date) {
        guard permission == .granted else { return }
        let request = BGAppRefreshTaskRequest(identifier: CheckSchedule.taskIdentifier)
        request.earliestBeginDate = date
        // Falla en el simulador y si el usuario ha desactivado la actualización en segundo plano.
        try? BGTaskScheduler.shared.submit(request)
    }
}
