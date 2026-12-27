import BackgroundTasks

/// Comprobación de versiones nuevas y de la conexión de los aparatos con la app cerrada.
enum BackgroundCheck {
    /// Hay que llamarlo antes de que la app termine de arrancar.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: CheckSchedule.taskIdentifier, using: nil) { task in
            // `BGTask` no es `Sendable`, pero nadie más lo usa y se puede terminar desde cualquier hilo.
            nonisolated(unsafe) let task = task
            let check = Task {
                await DevicesViewModel.shared.checkInBackground()
                task.setTaskCompleted(success: !Task.isCancelled)
            }
            task.expirationHandler = { check.cancel() }
        }
    }
}
