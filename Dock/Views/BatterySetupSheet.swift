import SwiftUI
import UniformTypeIdentifiers

/// Explica cómo hacer que el iPad apunte su batería con un atajo y permite elegir el archivo.
struct BatterySetupSheet: View {
    let deviceID: Device.ID

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var isPicking = false
    @State private var pickingIssue: String?

    var body: some View {
        NavigationStack {
            DockForm {
                if let device = model.device(deviceID) {
                    if let file = device.batteryFile { source(file, of: device) }
                    instructions
                    if device.batteryFile == nil { picker }
                }
            }
            .navigationTitle("Batería del iPad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar", systemImage: "xmark") { dismiss() }
                }
            }
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.plainText], onCompletion: use)
        }
        .presentationDragIndicator(.visible)
    }

    private func source(_ file: BatteryFile, of device: Device) -> some View {
        Section {
            LabeledContent(file.name) {
                if let battery = device.battery {
                    Text("\(battery.level.formatted(.percent)), \(battery.readAt, format: .relative(presentation: .named))")
                }
            }
            Button("Cambiar archivo") { isPicking = true }
            Button("Dejar de leer la batería", role: .destructive) {
                Task { await model.setBatteryFile(nil, for: deviceID) }
            }
        } header: {
            Text("Archivo")
        } footer: {
            if let issue = pickingIssue ?? model.batteryIssues[deviceID] {
                Text(issue).foregroundStyle(DockTheme.warning)
            }
        }
    }

    private var instructions: some View {
        Section {
            SetupStep(number: 1, text: "Abre **Atajos**, entra en **Automatización** y pulsa **+**.")
            SetupStep(
                number: 2,
                text: "Elige **App**, selecciona las que más uses y marca **Se abre** y **Ejecutar inmediatamente**."
            )
            SetupStep(
                number: 3,
                text: "Crea una automatización en blanco. Busca **batería** y añade la acción que obtiene su **nivel**."
            )
            SetupStep(
                number: 4,
                text: """
                Busca **archivo de texto** y añade la acción que **añade** a un archivo. Como nombre, escribe \
                **\(BatteryFile.suggestedName)**.
                """
            )
        } header: {
            Text("En el iPad")
        } footer: {
            Text("El iPad apuntará su batería cada vez que abras una de esas apps. Tarda un instante y no deja nada en marcha.")
        }
    }

    private var picker: some View {
        Section {
            SetupStep(
                number: 5,
                text: """
                Abre en el iPad una de las apps que has elegido, para que se cree el archivo. Después búscalo aquí: está \
                en iCloud Drive, en la carpeta **Atajos**.
                """
            )
            Button("Elegir archivo", systemImage: "folder") { isPicking = true }
        } header: {
            Text("En este iPhone")
        } footer: {
            if let pickingIssue { Text(pickingIssue).foregroundStyle(DockTheme.warning) }
        }
    }

    private func use(_ result: Result<URL, any Error>) {
        do {
            let file = try BatteryFile(picked: result.get())
            pickingIssue = nil
            Task { await model.setBatteryFile(file, for: deviceID) }
        } catch {
            pickingIssue = "No se ha podido usar ese archivo: \(error.localizedDescription)"
        }
    }
}

private struct SetupStep: View {
    let number: Int
    let text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "\(number).circle.fill").foregroundStyle(.tint)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Configurada") {
    BatterySetupSheet(deviceID: DemoData.iPad().id).dockPreview()
}
