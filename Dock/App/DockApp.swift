import SwiftUI

@main
struct DockApp: App {
    var body: some Scene {
        WindowGroup {
            DeviceListPlaceholder(devices: DemoData.devices())
        }
    }
}

/// Listado mínimo para verificar el proyecto; la interfaz definitiva llega en la fase 2.
private struct DeviceListPlaceholder: View {
    let devices: [Device]

    var body: some View {
        NavigationStack {
            List(devices) { device in
                Label(device.name, systemImage: device.type.symbolName)
                    .badge(device.updateStatus?.title ?? "")
            }
            .navigationTitle("Dock")
        }
    }
}
