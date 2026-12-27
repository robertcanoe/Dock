import SwiftUI

/// Contenedor principal: contenido de la pestaña activa y barra inferior flotante.
struct MainTabView: View {
    @Environment(Navigator.self) private var navigator
    @Environment(DevicesViewModel.self) private var model

    @State private var isSearching = false
    @State private var query = ""

    var body: some View {
        @Bindable var navigator = navigator

        ZStack {
            DockBackground()
            screen
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .sheet(item: $navigator.sheet) { sheet in
            switch sheet {
            case .detail(let id): DeviceDetailSheet(deviceID: id)
            case .edit(let id): if let device = model.device(id) { EditDeviceSheet(device: device) }
            case .add(let prefilled): AddDeviceSheet(prefilled: prefilled)
            case .settings: SettingsView()
            }
        }
    }

    @ViewBuilder
    private var screen: some View {
        if isSearching {
            SearchResultsView(query: query)
        } else {
            switch navigator.tab {
            case .library: DeviceGridView()
            case .nearby: NearbyScannerView()
            case .updates: UpdatesView()
            }
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        @Bindable var navigator = navigator

        Group {
            if isSearching {
                FloatingSearchBar(query: $query) {
                    withAnimation(.snappy) { isSearching = false }
                    query = ""
                }
            } else {
                FloatingTabBar(selection: $navigator.tab, pendingUpdates: model.pendingUpdates.count) {
                    withAnimation(.snappy) { isSearching = true }
                }
            }
        }
        .padding(.horizontal, DockTheme.margin)
        .padding(.vertical, 8)
    }
}

#Preview("Claro") {
    MainTabView().dockPreview()
}

#Preview("Oscuro") {
    MainTabView().dockPreview().preferredColorScheme(.dark)
}
