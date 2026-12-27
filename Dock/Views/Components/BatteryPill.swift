import SwiftUI

/// Batería en una tarjeta: el indicador y, si la lectura ya no es reciente, cuándo se tomó.
struct BatteryReading: View {
    let battery: BatteryInfo

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            BatteryPill(battery: battery)
            if battery.isOutdated() {
                Text(battery.readAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 4)
            }
        }
    }
}

/// Indicador compacto de batería: icono y porcentaje.
struct BatteryPill: View {
    let battery: BatteryInfo

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: battery.symbolName)
                .symbolRenderingMode(.hierarchical)
            Text(battery.level, format: .percent)
                .monospacedDigit()
        }
        .fixedSize()
        .font(.caption.weight(.semibold))
        .foregroundStyle(battery.tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(battery.tint.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Batería")
        .accessibilityValue(battery.accessibilityDescription)
    }
}

extension BatteryInfo {
    var tint: Color {
        if isCharging { return DockTheme.success }
        return isLow ? DockTheme.danger : .accentColor
    }

    var accessibilityDescription: String {
        [level.formatted(.percent), state.title].compactMap(\.self).joined(separator: ", ")
    }
}

#Preview {
    VStack {
        BatteryPill(battery: BatteryInfo(level: 82, state: .charging))
        BatteryPill(battery: BatteryInfo(level: 64, state: .unplugged))
        BatteryPill(battery: BatteryInfo(level: 12, state: .unplugged))
    }
    .padding()
}
