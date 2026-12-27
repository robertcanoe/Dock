import SwiftUI

/// Fila que pasa a columna con los tamaños de letra de accesibilidad, donde el contenido no cabría
/// en horizontal sin cortarse.
struct AdaptiveRow<Content: View>: View {
    var spacing: CGFloat = 14
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))

        layout { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Normal") {
    AdaptiveRow { Text("Mi iPhone"); BatteryPill(battery: BatteryInfo(level: 80)) }.padding()
}

#Preview("Letra grande") {
    AdaptiveRow { Text("Mi iPhone"); BatteryPill(battery: BatteryInfo(level: 80)) }
        .padding()
        .dynamicTypeSize(.accessibility2)
}
