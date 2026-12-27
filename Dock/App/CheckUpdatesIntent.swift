import AppIntents

/// Acción para la app Atajos. En una automatización, comprueba las actualizaciones a la hora exacta que
/// elija el usuario, sin depender de cuándo despierte iOS a Dock.
struct CheckUpdatesIntent: AppIntent {
    static let title: LocalizedStringResource = "Comprobar actualizaciones"
    static let description = IntentDescription("Mira si han salido versiones nuevas y te avisa si hay alguna.")

    @Dependency private var model: DevicesViewModel

    func perform() async throws -> some IntentResult {
        await model.checkForUpdatesInBackground()
        return .result()
    }
}
