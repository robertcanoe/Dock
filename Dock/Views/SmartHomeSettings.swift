import SwiftUI

/// Sección de Ajustes para conectar la cuenta de Smart Life.
struct SmartHomeSettings: View {
    @Environment(DevicesViewModel.self) private var model

    @State private var key = ""
    @State private var action = SettingsAction()
    @State private var isConfirmingRemoval = false

    /// Tuya ha dejado de aceptar la clave guardada: se pide otra sin perder los aparatos.
    private var needsKey: Bool {
        guard let error = action.error as? SmartHomeError else { return false }
        return error == .missingKey || error == .rejectedKey
    }

    var body: some View {
        Section {
            if model.isSmartHomeConnected, !needsKey { connected } else { keyField }
            if model.isSmartHomeConnected { disconnectButton }
            SettingsActionOutcome(action: action)
        } header: {
            Text("Smart Life")
        } footer: {
            Text(model.isSmartHomeConnected
                ? "El diagnóstico dice qué aparatos tienes y qué admiten, sin tu clave."
                : "Controla tus luces, aires y timbre con una clave de Tuya, la empresa que hay detrás de Smart Life. "
                    + "Se guarda en el llavero de este iPhone y solo se envía a Tuya.")
        }
        .onChange(of: model.isDemo) { action.finish() }
    }

    @ViewBuilder
    private var keyField: some View {
        SecureField("Clave de Tuya", text: $key, prompt: Text("Pega aquí tu clave (sk-…)"))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .onSubmit { action.run("Conectar", connect) }
        SettingsActionButton(title: "Conectar", action: action, work: connect)
            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        DocumentationLink(title: "Cómo conseguir la clave", page: "docs/smart-life.md")
    }

    @ViewBuilder
    private var connected: some View {
        LabeledContent("Aparatos en Dock", value: "\(model.devices.count { $0.type == .smartHome })")
        SettingsActionButton(title: "Probar conexión", action: action) {
            "Funciona. Tienes \(Self.devices(try await model.testSmartHome())) en Smart Life."
        }
        SettingsActionButton(title: "Sincronizar dispositivos", action: action) {
            "Al día: \(Self.devices(try await model.syncSmartHome()))."
        }
        Button("Copiar diagnóstico") {
            UIPasteboard.general.string = model.devices.smartHomeReport
            action.finish(message: "Diagnóstico copiado.")
        }
    }

    private var disconnectButton: some View {
        Button("Desconectar", role: .destructive) { isConfirmingRemoval = true }
            .confirmationDialog(
                "¿Desconectar Smart Life de Dock?", isPresented: $isConfirmingRemoval, titleVisibility: .visible
            ) {
                Button("Desconectar", role: .destructive, action: disconnect)
            } message: {
                Text("Se borran la clave y los aparatos de Dock. En la app de Smart Life no cambia nada.")
            }
    }

    private static func devices(_ count: Int) -> String { count == 1 ? "1 aparato" : "\(count) aparatos" }

    private func connect() async throws -> String {
        let count = try await model.connectSmartHome(key: key)
        key = ""
        return "Conectado: \(Self.devices(count))."
    }

    private func disconnect() {
        do {
            try model.disconnectSmartHome()
            action.finish()
        } catch {
            action.finish(error: error)
        }
    }
}

#Preview {
    DockForm { SmartHomeSettings() }.dockPreview()
}
