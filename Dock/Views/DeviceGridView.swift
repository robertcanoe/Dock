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
    /// La tarjeta que se está cambiando de sitio.
    @State private var reordering = DeviceReordering()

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
                    LazyVGrid(columns: columns, spacing: DockTheme.spacing) { items(label: card(for:)) }
                        .reorderingArea(devices, with: reordering, card: card(for:))
                case .list:
                    LazyVStack(spacing: 10) { items(label: row(for:)) }
                        .reorderingArea(devices, with: reordering, card: row(for:))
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

    private func card(for device: Device) -> DeviceCardView {
        DeviceCardView(device: device, issue: model.issues[device.id], connection: model.connection(of: device))
    }

    private func row(for device: Device) -> DeviceRowView {
        DeviceRowView(
            device: device, issue: model.issues[device.id], connection: model.connection(of: device), hasMenu: true
        )
    }

    /// Un botón por dispositivo, que abre su ficha. Si se mantiene pulsado, se cambia de sitio.
    private func items(label: @escaping (Device) -> some View) -> some View {
        let visible = devices
        return ForEach(visible) { device in
            Button {
                // Al soltar una tarjeta que se ha movido, no se abre.
                if reordering.dragged == nil { navigator.sheet = .detail(device.id) }
            } label: {
                label(device)
            }
            .buttonStyle(PressableStyle())
            .deviceMenu(for: device)
            .reorderable(device, among: visible, with: reordering)
        }
    }
}

#Preview {
    MainTabView().dockPreview()
}
