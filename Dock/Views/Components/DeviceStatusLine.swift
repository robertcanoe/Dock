import SwiftUI

/// Resumen del estado de un dispositivo: icono, título y un detalle opcional.
struct DeviceStatus: Hashable {
    let title: String
    var detail: String?
    let symbolName: String
    let tint: Color
}

extension Device {
    var status: DeviceStatus {
        guard let updateStatus else {
            return DeviceStatus(title: "Sin comprobar", symbolName: "questionmark.circle", tint: .secondary)
        }
        return DeviceStatus(
            title: updateStatus.title,
            detail: statusDetail(for: updateStatus),
            symbolName: updateStatus.symbolName,
            tint: updateStatus.tint
        )
    }

    private func statusDetail(for status: UpdateStatus) -> String? {
        switch status {
        case .notConfigured: "Toca para completar"
        case .unknown, .upToDate: installedVersionTitle
        case .available: nil
        }
    }

    /// «iOS 27.3.1», «Firmware 3.1908.0»…
    var installedVersionTitle: String? {
        guard let softwareName = type.softwareName, let installedVersion else { return nil }
        return "\(softwareName) \(installedVersion)"
    }
}

extension UpdateStatus {
    var tint: Color {
        switch self {
        case .notConfigured, .unknown: .secondary
        case .upToDate: DockTheme.success
        case .available: DockTheme.warning
        }
    }
}

struct DeviceStatusLine: View {
    let status: DeviceStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: status.symbolName)
                .font(.body.weight(.semibold))
                .foregroundStyle(status.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(status.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = status.detail {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
