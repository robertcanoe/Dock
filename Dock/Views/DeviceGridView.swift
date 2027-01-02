import SwiftUI

enum LibraryLayout: String {
    case grid
    case list

    var toggled: LibraryLayout { self == .grid ? .list : .grid }
}

/// Pestaña `Library`: cabecera y dispositivos en cuadrícula o lista.
struct DeviceGridView: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @AppStorage("libraryLayout") private var layout: LibraryLayout = .grid
    /// El que se está arrastrando para cambiarlo de sitio.
    @State private var dragged: Device.ID?

    var body: some View {
        @Bindable var navigator = navigator

        ScrollView {
            VStack(spacing: 18) {
                header
                LibraryFilterPicker(selection: $navigator.filter)
                OfflineBanner()
                if let issue = model.smartHomeIssue ?? model.vacuumIssue, !model.isOffline, navigator.filter != .personal {
                    IssueBanner(message: "Casa puede no estar al día. \(issue)")
                }
                if navigator.filter == .home, devices.isEmpty {
                    homeNotice
                }
                switch layout {
                case .grid:
                    LazyVGrid(columns: columns, spacing: DockTheme.spacing) {
                        items {
                            DeviceCardView(
                                device: $0, issue: model.issues[$0.id], connection: model.connection(of: $0)
                            )
                        }
                    }
                    .reorderingArea(dragged: $dragged)
                case .list:
                    LazyVStack(spacing: 10) {
                        items {
                            DeviceRowView(
                                device: $0, issue: model.issues[$0.id], connection: model.connection(of: $0)
                            )
                        }
                    }
                    .reorderingArea(dragged: $dragged)
                }
            }
            .padding(.horizontal, DockTheme.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        .defaultScrollAnchor(.launchScroll)
        #endif
        .refreshable { await model.pullToRefresh() }
    }

    private var header: some View {
        ScreenHeader(title: "Dock") {
            HeaderButton(title: "Refrescar todo", systemImage: "arrow.clockwise", isBusy: model.isRefreshing) {
                Task { await model.refreshAll() }
            }
            HeaderButton(
                title: layout == .grid ? "Ver como lista" : "Ver como cuadrícula",
                systemImage: layout == .grid ? "list.bullet" : "square.grid.2x2"
            ) {
                withAnimation(.snappy) { layout = layout.toggled }
            }
            HeaderButton(title: "Añadir dispositivo", systemImage: "plus") { navigator.sheet = .add(nil) }
        }
    }

    private var devices: [Device] { model.devices.filter(navigator.filter.includes) }

    /// Invita a conectar las cuentas de casa o, si ya lo están, a traer sus aparatos.
    private var homeNotice: some View {
        let isConnected = model.isSmartHomeConnected || model.dreameAccount != nil || model.starlinkAccount != nil
        return NoticeCard(
            title: isConnected ? "Aún no hay aparatos" : "Conecta tu casa",
            message: isConnected
                ? "Sincroniza en Ajustes los que tienes en Smart Life o en Dreamehome, o busca tu antena de Starlink."
                : "Las luces, los aires y el timbre, con tu cuenta de Smart Life. El robot aspirador, con la de Dreamehome. "
                    + "Y tu antena de Starlink.",
            artwork: .bulbOn,
            actionTitle: "Abrir Ajustes"
        ) {
            navigator.sheet = .settings
        }
    }

    /// Dos columnas en un iPhone normal y más si la pantalla es ancha; una sola con los tamaños de
    /// letra de accesibilidad.
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 135), spacing: DockTheme.spacing)]
    }

    /// Un botón por dispositivo, que abre su ficha y se puede arrastrar para cambiarlo de sitio.
    private func items(@ViewBuilder label: @escaping (Device) -> some View) -> some View {
        let visible = devices
        return ForEach(visible) { device in
            Button {
                navigator.sheet = .detail(device.id)
            } label: {
                label(device)
            }
            .buttonStyle(PressableStyle())
            .contentShape(
                [.contextMenuPreview, .dragPreview],
                RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous)
            )
            .contextMenu { DeviceMenuItems(device: device) }
            .reorderable(device, among: visible, dragged: $dragged)
            .deviceMenu(for: device)
        }
    }
}

#Preview {
    MainTabView().dockPreview()
}
