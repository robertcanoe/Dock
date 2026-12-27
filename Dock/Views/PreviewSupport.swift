import SwiftUI

extension View {
    /// Entorno con datos de demostración para las previews.
    func dockPreview() -> some View {
        environment(DevicesViewModel(devices: DemoData.devices()))
            .environment(Navigator())
    }
}
