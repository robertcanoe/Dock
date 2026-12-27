import AppIntents
import SwiftUI

@main
struct DockApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    @State private var model: DevicesViewModel
    @State private var navigator = Navigator()

    init() {
        let model = DevicesViewModel(isDemo: DemoMode.isEnabled, makeServices: DockServices.make)
        _model = State(initialValue: model)
        // Para la acción de Atajos, que se ejecuta sin interfaz.
        AppDependencyManager.shared.add(dependency: model)
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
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
        .backgroundTask(.appRefresh(UpdateSchedule.taskIdentifier)) { [model] in
            await model.checkForUpdatesInBackground()
        }
    }
}
