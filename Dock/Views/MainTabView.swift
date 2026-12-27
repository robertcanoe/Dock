import SwiftUI

/// Contenedor principal: contenido de la pestaña activa y barra inferior flotante.
struct MainTabView: View {
    @Environment(Navigator.self) private var navigator
    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        @Bindable var navigator = navigator

        ZStack {
            DockBackground()
            screen
            StatusBarFade()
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
        if let query = navigator.query {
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
            if navigator.query != nil {
                FloatingSearchBar(query: searchText) {
                    withAnimation(.snappy) { navigator.query = nil }
                }
            } else {
                FloatingTabBar(selection: $navigator.tab, pendingUpdates: model.pendingUpdates.count) {
                    withAnimation(.snappy) { navigator.query = "" }
                }
            }
        }
        .padding(.horizontal, DockTheme.margin)
        .padding(.vertical, 8)
    }

    /// Al cerrarse, el campo puede escribir una última vez su texto: eso no debe reabrir la búsqueda.
    private var searchText: Binding<String> {
        Binding {
            navigator.query ?? ""
        } set: { text in
            if navigator.query != nil { navigator.query = text }
        }
    }
}

/// Difumina con el propio fondo lo que pasa por debajo de la hora al deslizar. Sin deslizar no se nota.
private struct StatusBarFade: View {
    var body: some View {
        GeometryReader { proxy in
            DockBackground()
                .mask(alignment: .top) {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: proxy.safeAreaInsets.top + 6)
                }
                .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview("Claro") {
    MainTabView().dockPreview()
}

#Preview("Oscuro") {
    MainTabView().dockPreview().preferredColorScheme(.dark)
}
