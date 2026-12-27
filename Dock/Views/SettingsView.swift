import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appearance"

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "Sistema"
        case .light: "Claro"
        case .dark: "Oscuro"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct SettingsView: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    var body: some View {
        NavigationStack {
            DockForm {
                Section("Apariencia") {
                    Picker("Tema", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("Modo demo", isOn: demoMode)
                } footer: {
                    Text("Muestra dispositivos ficticios para probar la interfaz sin red ni Bluetooth. "
                        + "Tu biblioteca real se conserva.")
                }
                Section("Acerca de") {
                    LabeledContent("Versión", value: Bundle.main.versionDescription)
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        .presentationDragIndicator(.visible)
    }

    private var demoMode: Binding<Bool> {
        Binding {
            model.isDemo
        } set: { isOn in
            DemoMode.isEnabled = isOn
            Task { await model.setDemo(isOn) }
        }
    }
}

private extension Bundle {
    /// «1.0 (1)»: versión pública y número de compilación.
    var versionDescription: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView().dockPreview()
}
