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
        case .unknown: issue
        case .upToDate: installedVersion
        case .notConfigured, .available: nil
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
                title: "Sin configurar", symbolName: "slider.horizontal.3", tint: .secondary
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
            detail: status.latencyTitle ?? route.title,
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

/// Estado en una línea: icono de color, título y, si aporta algo, un dato breve.
struct DeviceStatusLine: View {
    let status: DeviceStatus

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.symbolName)
                .foregroundStyle(status.tint)
            Text([status.title, status.detail].compactMap { $0 }.joined(separator: " · "))
                .foregroundStyle(.primary.opacity(0.75))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                .minimumScaleFactor(0.8)
        }
        .font(.caption.weight(.medium))
        .accessibilityElement(children: .combine)
    }
}
