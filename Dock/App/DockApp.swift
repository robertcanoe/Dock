import SwiftUI

@main
struct DockApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    @State private var model = DevicesViewModel.shared
    @State private var navigator = Navigator()

    init() {
        BackgroundCheck.register()
    }

    @ViewBuilder
    private var screen: some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "dragLab") { DragLab() } else { MainTabView() }
        #else
        MainTabView()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            screen
                .environment(model)
                .environment(navigator)
                .preferredColorScheme(appearance.colorScheme)
                .alert(
                    "Biblioteca",
                    isPresented: Binding { model.storageIssue != nil } set: { if !$0 { model.storageIssue = nil } },
                    presenting: model.storageIssue
                ) { _ in
                    Button("Aceptar") {}
                } message: { issue in
                    Text(issue)
                }
                #if DEBUG
                .task { navigator.openLaunchScreen(devices: model.devices) }
                #endif
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: Task { await model.becomeActive() }
            case .background: model.alerts.scheduleNextCheck()
            default: break
            }
        }
    }
}

extension DevicesViewModel {
    /// La biblioteca de la app: la misma para la interfaz, las comprobaciones en segundo plano y la
    /// acción de Atajos, que se ejecuta sin interfaz.
    static let shared = DevicesViewModel(isDemo: DemoMode.isEnabled, makeServices: DockServices.make)
}
