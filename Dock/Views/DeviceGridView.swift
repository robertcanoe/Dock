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

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
                OfflineBanner()
                switch layout {
                case .grid:
                    LazyVGrid(columns: columns, spacing: DockTheme.spacing) {
                        items(menuAt: .bottomTrailing, inset: EdgeInsets(top: 0, leading: 0, bottom: 25, trailing: 8)) {
                            DeviceCardView(device: $0, issue: model.issues[$0.id])
                        }
                    }
                case .list:
                    LazyVStack(spacing: 10) {
                        items { DeviceRowView(device: $0, issue: model.issues[$0.id]) }
                    }
                }
            }
            .padding(.horizontal, DockTheme.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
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

    /// Dos columnas en un iPhone normal y más si la pantalla es ancha; una sola con los tamaños de
    /// letra de accesibilidad.
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 135), spacing: DockTheme.spacing)]
    }

    /// Un botón por dispositivo. En la cuadrícula lleva encima el de tres puntos, que va aparte para
    /// que cada uno responda a su toque.
    private func items(
        menuAt alignment: Alignment? = nil,
        inset: EdgeInsets = EdgeInsets(),
        @ViewBuilder label: @escaping (Device) -> some View
    ) -> some View {
        ForEach(model.devices) { device in
            Button {
                navigator.sheet = .detail(device.id)
            } label: {
                label(device)
            }
            .buttonStyle(PressableStyle())
            .contextMenu { DeviceMenuItems(device: device) }
            .overlay(alignment: alignment ?? .center) {
                if alignment != nil { DeviceMenu(device: device).padding(inset) }
            }
        }
    }
}

#Preview {
    MainTabView().dockPreview()
}
