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
    @Environment(\.openURL) private var openURL
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system
    @State private var isSigningInToStarlink = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                DockForm {
                    Section("Apariencia") {
                        Picker("Tema", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    SmartHomeSettings()
                    VacuumSettings()
                    StarlinkSettings(isSigningIn: $isSigningInToStarlink)
                    Section {
                        alertPermission
                    } header: {
                        Text("Avisos")
                    } footer: {
                        Text("Dock te avisa cuando sale una versión nueva de iOS, de iPadOS o del firmware de tu reloj. "
                            + "Con la app cerrada, iOS decide cuándo puede mirarlo y puede tardar unas horas.")
                    }
                    Section {
                        Toggle("Modo demo", isOn: demoMode)
                    } footer: {
                        Text("Muestra dispositivos ficticios para probar la interfaz sin red ni Bluetooth. "
                            + "Tu biblioteca real se conserva.")
                    }
                    Section("Acerca de") {
                        LabeledContent("Versión", value: Bundle.main.versionDescription)
                        DocumentationLink(title: "Novedades", page: "CHANGELOG.md")
                        DocumentationLink(title: "Guía de uso", page: "docs/guia.md")
                    }
                }
                #if DEBUG
                .task { await proxy.openLaunchRow() }
                #endif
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
        .sheet(isPresented: $isSigningInToStarlink) { StarlinkSignInSheet() }
    }

    @ViewBuilder
    private var alertPermission: some View {
        switch model.alerts.permission {
        case .granted:
            LabeledContent("Actualizaciones nuevas", value: "Activados")
        case .notDetermined:
            Button("Activar avisos") { Task { await model.alerts.requestPermission() } }
        case .denied:
            Button("Permitir avisos en Ajustes") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
        }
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

/// Enlace a una página de la documentación, que está en el repositorio.
struct DocumentationLink: View {
    let title: String
    /// Ruta del fichero dentro del repositorio.
    let page: String

    var body: some View {
        if let url = URL(string: "https://github.com/robertcanoe/Dock/blob/main/\(page)") {
            Link(title, destination: url)
        }
    }
}

private extension Bundle {
    /// «1.4.0 (52)»: versión pública y número de compilación.
    var versionDescription: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView().dockPreview()
}
