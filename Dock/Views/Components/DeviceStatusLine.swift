import SwiftUI

/// Resumen del estado de un dispositivo: icono, título y un detalle opcional.
struct DeviceStatus: Hashable {
    let title: String
    var detail: String?
    let symbolName: String
    let tint: Color
}

extension Device {
    var status: DeviceStatus { status(issue: nil) }

    /// Estado para mostrar. Mientras no haya datos, el detalle explica por qué ha fallado la
    /// última comprobación.
    func status(issue: String?) -> DeviceStatus {
        guard let updateStatus else { return connectivityStatus(issue: issue) }
        let detail: String? = switch updateStatus {
        case .notConfigured: "Toca para completar"
        case .unknown: issue ?? installedVersionTitle
        case .upToDate: installedVersionTitle
        case .available: nil
        }
        return DeviceStatus(
            title: updateStatus.title,
            detail: detail,
            symbolName: updateStatus.symbolName,
            tint: updateStatus.tint
        )
    }

    private func connectivityStatus(issue: String?) -> DeviceStatus {
        guard let host, !host.endpoints.isEmpty else {
            return DeviceStatus(
                title: "Sin configurar", detail: "Toca para completar",
                symbolName: "slider.horizontal.3", tint: .secondary
            )
        }
        guard let status = host.status else {
            return DeviceStatus(title: "Sin comprobar", detail: issue, symbolName: "questionmark.circle", tint: .secondary)
        }
        guard let route = status.route else {
            return DeviceStatus(title: "Sin conexión", detail: issue, symbolName: "wifi.slash", tint: .secondary)
        }
        return DeviceStatus(
            title: "En línea",
            detail: [route.title, status.latencyTitle].compactMap { $0 }.joined(separator: " · "),
            symbolName: "checkmark.circle.fill",
            tint: DockTheme.success
        )
    }

    /// «iOS 27.3.1», «Firmware 3.1908.0»…
    var installedVersionTitle: String? {
        guard let softwareName = type.softwareName, let installedVersion else { return nil }
        return "\(softwareName) \(installedVersion)"
    }
}

extension HostStatus {
    /// «14 ms», o `nil` si el equipo contestó sin aceptar ninguna conexión.
    var latencyTitle: String? {
        latency.map { "\(max(1, Int(($0 * 1000).rounded()))) ms" }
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
