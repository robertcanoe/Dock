import SwiftUI

/// Barra inferior flotante: cápsula con las pestañas y botón circular de búsqueda.
struct FloatingTabBar: View {
    @Binding var selection: DockTab
    let pendingUpdates: Int
    let onSearch: () -> Void

    @Namespace private var namespace

    private let height: CGFloat = 60

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(DockTab.allCases) { tab in
                    button(for: tab)
                }
            }
            .padding(5)
            .frame(height: height)
            .glassControl(in: Capsule())
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)

            Button("Buscar", systemImage: "magnifyingglass", action: onSearch)
                .labelStyle(.iconOnly)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: height, height: height)
                .contentShape(Circle())
                .glassControl(in: Circle())
                .accessibilityShowsLargeContentViewer()
        }
        .buttonStyle(.plain)
    }

    private func button(for tab: DockTab) -> some View {
        let isSelected = tab == selection

        return Button {
            withAnimation(.snappy(duration: 0.3)) { selection = tab }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(height: 21)
                    .overlay(alignment: .topTrailing) { badge(for: tab) }
                Text(tab.title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.65)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color.accentColor.opacity(0.16))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                }
            }
            .contentShape(Capsule())
        }
        // Como la barra del sistema, no crece con la letra: al mantener pulsado se ve en grande.
        .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.symbolName) }
        .accessibilityLabel(tab.title)
        .accessibilityValue(tab == .updates && pendingUpdates > 0 ? "\(pendingUpdates) pendientes" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func badge(for tab: DockTab) -> some View {
        if tab == .updates, pendingUpdates > 0 {
            Text(pendingUpdates, format: .number)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .frame(minWidth: 16, minHeight: 16)
                .background(Color(light: 0xE0592A, dark: 0xE8703F), in: Capsule())
                .offset(x: 11, y: -5)
        }
    }
}

/// Campo de búsqueda que sustituye a la barra de pestañas.
struct FloatingSearchBar: View {
    @Binding var query: String
    let onClose: () -> Void

    @FocusState private var isFocused: Bool

    private let height: CGFloat = 52

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Buscar dispositivos", text: $query)
                    .focused($isFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 18)
            .frame(height: height)
            .glassControl(in: Capsule())

            Button("Cerrar búsqueda", systemImage: "xmark", action: onClose)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .buttonStyle(.plain)
                .frame(width: height, height: height)
                .contentShape(Circle())
                .glassControl(in: Circle())
        }
        .onAppear { isFocused = true }
    }
}
