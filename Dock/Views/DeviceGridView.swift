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
                        items { DeviceCardView(device: $0, issue: model.issues[$0.id]) }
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
        ScreenHeader(title: "Dock", subtitle: summary) {
            HeaderButton(title: "Ajustes", systemImage: "gearshape") { navigator.sheet = .settings }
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

    private var summary: String {
        let pending = model.pendingUpdates.count
        return switch pending {
        case 0: "Todo al día"
        case 1: "1 actualización"
        default: "\(pending) actualizaciones"
        }
    }

    /// Dos columnas en un iPhone normal y más si la pantalla es ancha; una sola con los tamaños de
    /// letra de accesibilidad.
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 135), spacing: DockTheme.spacing)]
    }

    private func items(@ViewBuilder label: @escaping (Device) -> some View) -> some View {
        ForEach(model.devices) { device in
            Button {
                navigator.sheet = .detail(device.id)
            } label: {
                label(device)
            }
            .buttonStyle(PressableStyle())
            .contextMenu {
                Button("Comprobar ahora", systemImage: "arrow.clockwise") {
                    Task { await model.refresh(device.id) }
                }
                Button("Editar", systemImage: "pencil") { navigator.sheet = .edit(device.id) }
            }
        }
    }
}

#Preview {
    MainTabView().dockPreview()
}
