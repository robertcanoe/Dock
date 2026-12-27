import SwiftUI

/// Símbolo sobre un disco de cristal azulado, para lo que no tiene imagen propia.
struct DeviceIcon: View {
    let symbolName: String
    var size: CGFloat = 46

    var body: some View {
        Image(systemName: symbolName)
            .font(.system(size: size * 0.48, weight: .medium))
            .foregroundStyle(
                LinearGradient(
                    colors: [Color(light: 0x3E93FF, dark: 0xBBDCFF), Color(light: 0x2450C9, dark: 0x6FA6FF)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: size, height: size)
            .background(
                Color(light: 0x4FA3FF, dark: 0x6FA6FF, lightAlpha: 0.16, darkAlpha: 0.18),
                in: Circle()
            )
            .overlay { Circle().strokeBorder(DockTheme.edge, lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        ForEach(DeviceType.allCases) { DeviceIcon(symbolName: $0.symbolName) }
    }
    .padding()
}
