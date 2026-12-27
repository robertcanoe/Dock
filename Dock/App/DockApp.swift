import SwiftUI

@main
struct DockApp: App {
    @State private var model = DevicesViewModel(devices: DemoData.devices())
    @State private var navigator = Navigator()
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(model)
                .environment(navigator)
                .preferredColorScheme(appearance.colorScheme)
                .onAppear {
                    #if DEBUG
                    navigator.openLaunchScreen(devices: model.devices)
                    #endif
                }
        }
    }
}
