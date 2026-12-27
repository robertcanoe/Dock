import SwiftUI

/// Batería en una fila: el indicador y, si la lectura ya no es reciente, cuándo se tomó.
struct BatteryReading: View {
    let battery: BatteryInfo

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            BatteryPill(battery: battery)
            BatteryAge(battery: battery).padding(.trailing, 4)
        }
    }
}

/// Batería en la esquina de una tarjeta. Va en columna para caber junto a la imagen sin taparla.
struct BatteryCorner: View {
    let battery: BatteryInfo

    @ScaledMetric(relativeTo: .caption2) private var width: CGFloat = 31

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            VStack(alignment: .trailing, spacing: 1) {
                Image(systemName: battery.symbolName)
                    .font(.footnote)
                    .symbolRenderingMode(.hierarchical)
                Text(battery.percentage)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: width, alignment: .trailing)
            }
            .foregroundStyle(battery.tint)
            .batteryAccessibility(battery)
            BatteryAge(battery: battery)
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
            Text(battery.percentage)
                .monospacedDigit()
        }
        .fixedSize()
        .font(.caption.weight(.semibold))
        .foregroundStyle(battery.tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(battery.tint.opacity(0.14), in: Capsule())
        .batteryAccessibility(battery)
    }
}

/// «hace 2 h», solo si la lectura ya no es reciente.
private struct BatteryAge: View {
    let battery: BatteryInfo

    var body: some View {
        if battery.isOutdated() {
            Text(battery.readAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

private extension View {
    /// VoiceOver lee «Batería, 80 %, cargando» en vez del icono y el número por separado.
    func batteryAccessibility(_ battery: BatteryInfo) -> some View {
        accessibilityElement(children: .ignore)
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
        [(isRounded ? "Aproximadamente " : "") + level.formatted(.percent), state.title]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

#Preview {
    let batteries = [
        BatteryInfo(level: 82, state: .charging),
        BatteryInfo(level: 64, state: .unplugged),
        BatteryInfo(level: 12, state: .unplugged, readAt: .now.addingTimeInterval(-7200))
    ]
    VStack(spacing: 16) {
        ForEach(batteries, id: \.self) { battery in
            HStack(spacing: 30) {
                BatteryReading(battery: battery)
                BatteryCorner(battery: battery)
            }
        }
    }
    .padding()
}
