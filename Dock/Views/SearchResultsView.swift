import SwiftUI

/// Dispositivos que coinciden con el texto de la barra de búsqueda.
struct SearchResultsView: View {
    let query: String

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let results = model.devices(matching: query)

        ScrollView {
            LazyVStack(spacing: 10) {
                ScreenHeader(title: "Buscar") {}
                    .padding(.bottom, 12)
                ForEach(results) { device in
                    Button {
                        navigator.sheet = .detail(device.id)
                    } label: {
                        DeviceRowView(
                            device: device, issue: model.issues[device.id], connection: model.connection(of: device)
                        )
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, DockTheme.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if results.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }
}

#Preview {
    SearchResultsView(query: "iP").background { DockBackground() }.dockPreview()
}
