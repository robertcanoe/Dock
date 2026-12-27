import SwiftUI

/// Cápsula compacta para elegir qué dispositivos se ven en `Library`.
struct LibraryFilterPicker: View {
    @Binding var selection: LibraryFilter

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(LibraryFilter.allCases) { button(for: $0) }
        }
        .padding(4)
        .glassControl(in: Capsule())
        // Con letras más grandes no caben las tres opciones.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filtro")
    }

    private func button(for filter: LibraryFilter) -> some View {
        let isSelected = filter == selection

        return Button {
            withAnimation(.snappy(duration: 0.3)) { selection = filter }
        } label: {
            Text(filter.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.65)))
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(Color.accentColor.opacity(0.16))
                            .matchedGeometryEffect(id: "selection", in: namespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var filter = LibraryFilter.all
    LibraryFilterPicker(selection: $filter)
        .padding()
        .frame(maxHeight: .infinity)
        .background { DockBackground() }
}
