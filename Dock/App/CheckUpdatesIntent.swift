import AppIntents

/// Acción para la app Atajos. En una automatización, comprueba los dispositivos a la hora exacta que elija
/// el usuario, sin depender de cuándo despierte iOS a Dock. El nombre del tipo la identifica en los atajos
/// que ya la usan, así que no se puede cambiar.
struct CheckUpdatesIntent: AppIntent {
    static let title: LocalizedStringResource = "Comprobar dispositivos"
    static let description = IntentDescription(
        "Mira si han salido versiones nuevas y si los aparatos de casa siguen conectados, y te avisa si hay algo."
    )

    // `AppDependencyManager` serviría para pasar la biblioteca, pero al usarlo mientras arranca la app
    // iOS pierde su color de acento.
    @MainActor
    func perform() async throws -> some IntentResult {
        await DevicesViewModel.shared.checkInBackground()
        return .result()
    }
}
