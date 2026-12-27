import AppIntents

/// Acción para la app Atajos. En una automatización, comprueba las actualizaciones a la hora exacta que
/// elija el usuario, sin depender de cuándo despierte iOS a Dock.
struct CheckUpdatesIntent: AppIntent {
    static let title: LocalizedStringResource = "Comprobar actualizaciones"
    static let description = IntentDescription("Mira si han salido versiones nuevas y te avisa si hay alguna.")

    // `AppDependencyManager` serviría para pasar la biblioteca, pero al usarlo mientras arranca la app
    // iOS pierde su color de acento.
    @MainActor
    func perform() async throws -> some IntentResult {
        await DevicesViewModel.shared.checkForUpdatesInBackground()
        return .result()
    }
}
