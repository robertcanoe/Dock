import Observation
import SwiftUI

/// Acción de Ajustes que tarda, como entrar en una cuenta: cuál está en marcha y cómo ha acabado la última.
@MainActor
@Observable
final class SettingsAction {
    /// Título del botón que se ha pulsado.
    private(set) var running: String?
    private(set) var message: String?
    private(set) var error: (any Error)?

    /// `work` devuelve lo que se enseña si va bien.
    func run(_ title: String, _ work: @escaping @MainActor () async throws -> String) {
        guard running == nil else { return }
        running = title
        finish()
        Task {
            do { message = try await work() } catch { self.error = error }
            running = nil
        }
    }

    /// Deja apuntado un resultado que no ha tardado nada.
    func finish(message: String? = nil, error: (any Error)? = nil) {
        self.message = message
        self.error = error
    }
}

/// Botón de una de esas acciones, con su indicador de progreso.
struct SettingsActionButton: View {
    let title: String
    let action: SettingsAction
    let work: @MainActor () async throws -> String

    var body: some View {
        Button {
            action.run(title, work)
        } label: {
            HStack {
                Text(title)
                Spacer()
                if action.running == title { ProgressView() }
            }
        }
        .disabled(action.running != nil)
    }
}

/// Cómo ha acabado la última acción.
struct SettingsActionOutcome: View {
    let action: SettingsAction

    var body: some View {
        if let text = action.error?.localizedDescription ?? action.message {
            let isError = action.error != nil
            Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(isError ? DockTheme.warning : DockTheme.success)
        }
    }
}
