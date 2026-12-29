import SwiftUI

/// Sección de Ajustes para añadir la antena de Starlink y entrar en la cuenta.
struct StarlinkSettings: View {
    @Environment(DevicesViewModel.self) private var model

    /// La ventana la abre `SettingsView`: colgada de una sección, SwiftUI la repite en cada fila y se cierra sola.
    @Binding var isSigningIn: Bool

    @State private var action = SettingsAction()
    @State private var isConfirmingSignOut = false

    private var dish: Device? { model.devices.first { $0.type == .starlink } }

    var body: some View {
        Section {
            if let dish {
                LabeledContent("Antena", value: dish.modelName ?? dish.name)
            } else {
                SettingsActionButton(title: "Buscar la antena en casa", action: action) {
                    try await model.findStarlink()
                    return "Encontrada. Ya está en Library."
                }
            }
            if let account = model.starlinkAccount, !model.isStarlinkSessionExpired {
                LabeledContent("Cuenta", value: account)
            } else {
                Button("Iniciar sesión en Starlink") { isSigningIn = true }
            }
            if dish != nil { checks }
            if model.starlinkAccount != nil { signOutButton }
            SettingsActionOutcome(action: action)
            DocumentationLink(title: "Cómo funciona", page: "docs/starlink.md")
                .id("starlink")
        } header: {
            Text("Starlink")
        } footer: {
            Text(footer)
        }
        .onChange(of: model.isDemo) { action.finish() }
    }

    private var footer: String {
        if model.isStarlinkSessionExpired {
            "La sesión ha caducado. En casa se sigue viendo todo; para verlo desde fuera, vuelve a entrar."
        } else if model.starlinkAccount == nil {
            "En casa, con el wifi de Starlink, la antena contesta sin cuenta. Para verla desde fuera, inicia sesión: la "
                + "contraseña se escribe en la web de Starlink y Dock solo guarda la sesión, en el llavero de este iPhone."
        } else {
            "Dock solo lee: no cambia nada en tu antena ni en tu cuenta. Starlink no tiene un acceso oficial para otras "
                + "apps, así que si cambia su servicio puede dejar de funcionar."
        }
    }

    @ViewBuilder
    private var checks: some View {
        SettingsActionButton(title: "Probar conexión", action: action) {
            await model.testStarlink()
                .map { "\($0.route.title): \($0.error?.localizedDescription ?? "funciona.")" }
                .joined(separator: "\n")
        }
        Button("Copiar diagnóstico") {
            UIPasteboard.general.string = model.devices.starlinkReport
            action.finish(message: "Diagnóstico copiado.")
        }
    }

    private var signOutButton: some View {
        Button("Cerrar sesión", role: .destructive) { isConfirmingSignOut = true }
            .confirmationDialog(
                "¿Cerrar la sesión de Starlink en Dock?", isPresented: $isConfirmingSignOut, titleVisibility: .visible
            ) {
                Button("Cerrar sesión", role: .destructive, action: signOut)
            } message: {
                Text("La antena se queda en Dock, pero solo se verá en casa.")
            }
    }

    private func signOut() {
        do {
            try model.disconnectStarlink()
            action.finish()
        } catch {
            action.finish(error: error)
        }
    }
}

#Preview {
    DockForm { StarlinkSettings(isSigningIn: .constant(false)) }.dockPreview()
}
