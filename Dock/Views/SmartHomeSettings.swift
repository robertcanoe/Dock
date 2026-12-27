import SwiftUI

/// Sección de Ajustes para conectar la cuenta de Smart Life.
struct SmartHomeSettings: View {
    @Environment(DevicesViewModel.self) private var model

    @State private var key = ""
    /// Tuya ha dejado de aceptar la clave guardada: se pide otra sin perder los aparatos.
    @State private var needsKey = false
    @State private var running: Action?
    @State private var outcome: Outcome?
    @State private var isConfirmingRemoval = false

    private enum Action {
        case connect
        case test
        case sync
    }

    private struct Outcome {
        let message: String
        var isError = false
    }

    var body: some View {
        Section {
            if model.isSmartHomeConnected, !needsKey { connected } else { keyField }
            if model.isSmartHomeConnected { disconnectButton }
            if let outcome {
                Label(
                    outcome.message,
                    systemImage: outcome.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(outcome.isError ? DockTheme.warning : DockTheme.success)
            }
        } header: {
            Text("Smart Life")
        } footer: {
            Text(model.isSmartHomeConnected
                ? "El diagnóstico dice qué aparatos tienes y qué admiten, sin tu clave."
                : "Controla tus luces, aires y timbre con una clave de Tuya, la empresa que hay detrás de Smart Life. "
                    + "Se guarda en el llavero de este iPhone y solo se envía a Tuya.")
        }
        .onChange(of: model.isDemo) {
            outcome = nil
            needsKey = false
        }
    }

    @ViewBuilder
    private var keyField: some View {
        SecureField("Clave de Tuya", text: $key, prompt: Text("Pega aquí tu clave (sk-…)"))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .onSubmit(connect)
        actionButton("Conectar", .connect, action: connect)
            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if let guide = URL(string: "https://github.com/robertcanoe/Dock#smart-life") {
            Link("Cómo conseguir la clave", destination: guide)
        }
    }

    @ViewBuilder
    private var connected: some View {
        LabeledContent("Aparatos en Dock", value: "\(model.devices.count { $0.type == .smartHome })")
        actionButton("Probar conexión", .test) {
            run(.test) { "Funciona. Tienes \(Self.devices(try await model.testSmartHome())) en Smart Life." }
        }
        actionButton("Sincronizar dispositivos", .sync) {
            run(.sync) { "Al día: \(Self.devices(try await model.syncSmartHome()))." }
        }
        Button("Copiar diagnóstico") {
            UIPasteboard.general.string = model.devices.smartHomeReport
            outcome = Outcome(message: "Diagnóstico copiado.")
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

    private func actionButton(_ title: String, _ kind: Action, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if running == kind { ProgressView() }
            }
        }
        .disabled(running != nil)
    }

    private static func devices(_ count: Int) -> String { count == 1 ? "1 aparato" : "\(count) aparatos" }

    private func connect() {
        run(.connect) {
            let count = try await model.connectSmartHome(key: key)
            key = ""
            needsKey = false
            return "Conectado: \(Self.devices(count))."
        }
    }

    private func disconnect() {
        do {
            try model.disconnectSmartHome()
            outcome = nil
            needsKey = false
        } catch {
            outcome = Outcome(message: error.localizedDescription, isError: true)
        }
    }

    private func run(_ action: Action, _ work: @escaping () async throws -> String) {
        guard running == nil else { return }
        running = action
        outcome = nil
        Task {
            do {
                outcome = Outcome(message: try await work())
            } catch {
                outcome = Outcome(message: error.localizedDescription, isError: true)
                let keyErrors: [SmartHomeError] = [.missingKey, .rejectedKey]
                needsKey = (error as? SmartHomeError).map(keyErrors.contains) ?? false
            }
            running = nil
        }
    }
}

#Preview {
    DockForm { SmartHomeSettings() }.dockPreview()
}
