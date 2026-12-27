import SwiftUI

@main
struct DockApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    @State private var model = DevicesViewModel(isDemo: DemoMode.isEnabled, makeServices: DockServices.make)
    @State private var navigator = Navigator()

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
                .onAppear {
                    #if DEBUG
                    navigator.openLaunchScreen(devices: model.devices)
                    #endif
                }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            Task { await model.becomeActive() }
        }
    }
}
