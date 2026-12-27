import SwiftUI

/// Fila con una imagen, un texto y algo a la derecha. Con los tamaños de letra de accesibilidad el
/// texto baja a su propia línea, porque entre los otros dos no cabría.
struct AdaptiveRow<Leading: View, Content: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let content: Content
    @ViewBuilder let trailing: Trailing

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    leading
                    Spacer()
                    trailing
                }
                content
            }
        } else {
            HStack(spacing: 14) {
                leading
                content
                Spacer(minLength: 0)
                trailing
            }
        }
    }
}

#Preview("Normal") {
    AdaptiveRow {
        DeviceThumbnail(.iPhone)
    } content: {
        Text("Mi iPhone")
    } trailing: {
        BatteryPill(battery: BatteryInfo(level: 80))
    }
    .padding()
}

#Preview("Letra grande") {
    AdaptiveRow {
        DeviceThumbnail(.iPhone)
    } content: {
        Text("Mi iPhone")
    } trailing: {
        BatteryPill(battery: BatteryInfo(level: 80))
    }
    .padding()
    .dynamicTypeSize(.accessibility2)
}
