import BackgroundTasks

/// Comprobación de versiones nuevas con la app cerrada.
enum BackgroundCheck {
    /// Hay que llamarlo antes de que la app termine de arrancar.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: UpdateSchedule.taskIdentifier, using: nil) { task in
            // `BGTask` no es `Sendable`, pero nadie más lo usa y se puede terminar desde cualquier hilo.
            nonisolated(unsafe) let task = task
            let check = Task {
                await DevicesViewModel.shared.checkForUpdatesInBackground()
                task.setTaskCompleted(success: !Task.isCancelled)
            }
            task.expirationHandler = { check.cancel() }
        }
    }
}
