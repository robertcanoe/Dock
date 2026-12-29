import Foundation
import Observation

/// Espera a que el usuario termine de entrar en la web de Starlink y conecta su cuenta.
@MainActor
@Observable
final class StarlinkSignIn {
    /// Ya hay una sesión y se está probando.
    private(set) var isChecking = false
    /// Por qué no ha valido.
    private(set) var issue: String?

    /// Intentos antes de decir que algo no va.
    private static let patience = 5

    /// Lee la sesión de la página una vez por segundo hasta que Starlink la acepta.
    ///
    /// Se completa en varios saltos, así que la primera que se ve puede no valer todavía: en cada intento se vuelve a
    /// leer. Si sigue sin valer se dice por qué, para no dejar al usuario delante de una página en la que ya ha
    /// entrado, y se insiste más despacio, por si le falta algún paso.
    func run(
        in model: DevicesViewModel, pause: Duration = .seconds(1), reading page: @MainActor () async -> StarlinkSession?
    ) async {
        var failures = 0
        while !Task.isCancelled {
            let session = await page()
            isChecking = session != nil && failures < Self.patience
            if let session {
                do {
                    guard try await model.connectStarlink(with: session) > 0 else { throw StarlinkError.noDishes }
                    return
                } catch {
                    failures += 1
                    if failures >= Self.patience {
                        isChecking = false
                        let isIn = model.starlinkAccount != nil && !model.isStarlinkSessionExpired
                        issue = Self.explanation(of: error, isIn: isIn)
                    }
                }
            }
            try? await Task.sleep(for: failures < Self.patience ? pause : pause * 10)
        }
    }

    private static func explanation(of error: any Error, isIn: Bool) -> String {
        let outcome = isIn ? "Has entrado, pero no se ha podido leer tu antena." : "Dock no ha podido usar tu cuenta."
        return "\(outcome) \(error.localizedDescription)"
    }
}
