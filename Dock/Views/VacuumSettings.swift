import SwiftUI

/// Sección de Ajustes para entrar en la cuenta de Dreamehome.
struct VacuumSettings: View {
    @Environment(DevicesViewModel.self) private var model

    @State private var credentials = DreameCredentials()
    @State private var action = SettingsAction()
    @State private var isConfirmingRemoval = false

    /// La sesión guardada ya no vale: se pide la contraseña sin perder los robots.
    private var needsPassword: Bool {
        switch action.error as? DreameError {
        case .signedOut, .expiredSession, .wrongCredentials: true
        default: model.isDreameSessionExpired
        }
    }

    var body: some View {
        Section {
            if model.dreameAccount != nil, !needsPassword { connected } else { signInForm }
            if model.dreameAccount != nil { signOutButton }
            SettingsActionOutcome(action: action)
        } header: {
            Text("Dreamehome")
        } footer: {
            Text(footer)
        }
        .onChange(of: model.isDemo) { action.finish() }
        .onChange(of: model.dreameAccount, initial: true) { _, account in credentials.email = account ?? "" }
    }

    private var footer: String {
        if model.dreameAccount == nil {
            "Controla tu robot aspirador con la misma cuenta que usas en Dreamehome. Dock no guarda la contraseña, "
                + "solo la sesión, en el llavero de este iPhone. Dreame no tiene un acceso oficial para otras apps: "
                + "si cambia su servicio, esto puede dejar de funcionar."
        } else if needsPassword {
            "La sesión ha caducado. Escribe otra vez la contraseña: tus robots se quedan como estaban."
        } else {
            "El diagnóstico dice qué robots tienes y cómo están, sin tu cuenta."
        }
    }

    private var isComplete: Bool { !credentials.email.isEmpty && !credentials.password.isEmpty }

    @ViewBuilder
    private var signInForm: some View {
        TextField("Email", text: $credentials.email, prompt: Text("Email"))
            .textContentType(.username)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        SecureField("Contraseña", text: $credentials.password, prompt: Text("Contraseña"))
            .textContentType(.password)
            .submitLabel(.go)
            .onSubmit { if isComplete { action.run("Iniciar sesión", signIn) } }
        Picker("Región", selection: $credentials.region) {
            ForEach(DreameRegion.allCases) { Text($0.title).tag($0) }
        }
        SettingsActionButton(title: "Iniciar sesión", action: action, work: signIn)
            .disabled(!isComplete)
        DocumentationLink(title: "Si no puedes entrar", page: "docs/dreame.md")
    }

    @ViewBuilder
    private var connected: some View {
        if let account = model.dreameAccount { LabeledContent("Cuenta", value: account) }
        LabeledContent("Robots en Dock", value: "\(model.devices.count { $0.type == .vacuum })")
        SettingsActionButton(title: "Probar conexión", action: action) {
            "Funciona. \(Self.robots(try await model.testDreame()))"
        }
        SettingsActionButton(title: "Sincronizar robots", action: action) {
            "Al día. \(Self.robots(try await model.syncVacuums()))"
        }
        Button("Copiar diagnóstico") {
            UIPasteboard.general.string = model.devices.vacuumReport
            action.finish(message: "Diagnóstico copiado.")
        }
    }

    private var signOutButton: some View {
        Button("Cerrar sesión", role: .destructive) { isConfirmingRemoval = true }
            .confirmationDialog(
                "¿Cerrar la sesión de Dreamehome en Dock?", isPresented: $isConfirmingRemoval, titleVisibility: .visible
            ) {
                Button("Cerrar sesión", role: .destructive, action: signOut)
            } message: {
                Text("Se borran la sesión y los robots de Dock. En la app de Dreamehome no cambia nada.")
            }
    }

    private static func robots(_ count: Int) -> String {
        switch count {
        case 0: "La cuenta no tiene ningún robot aspirador."
        case 1: "Hay 1 robot en la cuenta."
        default: "Hay \(count) robots en la cuenta."
        }
    }

    private func signIn() async throws -> String {
        let count = try await model.connectDreame(with: credentials)
        credentials.password = ""
        return "Dentro. \(Self.robots(count))"
    }

    private func signOut() {
        do {
            try model.disconnectDreame()
            action.finish()
        } catch {
            action.finish(error: error)
        }
    }
}

#Preview {
    DockForm { VacuumSettings() }.dockPreview()
}
