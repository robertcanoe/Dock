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
        if let home { return home.status }
        if let vacuum { return vacuum.status }
        if let starlink { return starlink.status(issue: issue) }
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
            return DeviceStatus(title: "Offline", detail: issue, symbolName: "wifi.slash", tint: .secondary)
        }
        return DeviceStatus(
            title: "Online",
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

extension SmartHomeState {
    /// «Encendida», «22 °C · Frío», «Online»…
    var status: DeviceStatus {
        guard isOnline else { return DeviceStatus(title: "Offline", symbolName: "wifi.slash", tint: .secondary) }
        guard let isOn else {
            return DeviceStatus(title: "Online", symbolName: "checkmark.circle.fill", tint: DockTheme.success)
        }
        guard isOn else {
            return DeviceStatus(
                title: powerTitle(isOn: false), symbolName: kind == .light ? "lightbulb" : "power", tint: .secondary
            )
        }
        let climate = [targetTemperature?.degrees, climateMode?.title].compactMap(\.self)
        if kind == .airConditioner, !climate.isEmpty {
            return DeviceStatus(
                title: climate.joined(separator: " · "),
                symbolName: climateMode?.symbolName ?? "thermometer.medium",
                tint: climateMode == .heat ? DockTheme.warning : .accentColor
            )
        }
        return kind == .light
            ? DeviceStatus(title: powerTitle(isOn: true), symbolName: "lightbulb.fill", tint: DockTheme.lamp)
            : DeviceStatus(title: powerTitle(isOn: true), symbolName: "power", tint: DockTheme.success)
    }
}

extension VacuumState {
    /// «Limpiando · 84 %», «En base · 100 %»…
    var status: DeviceStatus {
        guard isOnline else { return DeviceStatus(title: "Offline", symbolName: "wifi.slash", tint: .secondary) }
        return DeviceStatus(
            title: activity.title, detail: battery?.percentage, symbolName: activity.symbolName, tint: activity.tint
        )
    }
}

extension StarlinkState {
    /// «Conectada · 28 ms», «Buscando satélites»…
    func status(issue: String?) -> DeviceStatus {
        // No es que esté desconectada: es que ahora no se le puede preguntar.
        if issue != nil {
            return DeviceStatus(title: "Sin acceso", symbolName: "questionmark.circle", tint: .secondary)
        }
        if isLost { return DeviceStatus(title: "Offline", symbolName: "wifi.slash", tint: .secondary) }
        if let outage = status.outage {
            return DeviceStatus(
                title: outage.cause.title, symbolName: "exclamationmark.triangle.fill", tint: DockTheme.danger
            )
        }
        if status.suspension != nil {
            return DeviceStatus(title: "Sin servicio", symbolName: "exclamationmark.triangle.fill", tint: DockTheme.danger)
        }
        guard lastSeen != nil else {
            return DeviceStatus(title: "Buscándola", symbolName: "magnifyingglass", tint: .secondary)
        }
        return DeviceStatus(
            title: "Conectada", detail: status.latency.map { "\(Int($0.rounded())) ms" },
            symbolName: "checkmark.circle.fill", tint: DockTheme.success
        )
    }
}

private extension VacuumState.Activity {
    var symbolName: String {
        switch self {
        case .docked: "house.fill"
        case .charging: "bolt.fill"
        case .cleaning: "wind"
        case .paused: "pause.circle.fill"
        case .returning: "arrow.uturn.backward.circle.fill"
        case .idle: "zzz"
        case .error: "exclamationmark.triangle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .docked, .charging: DockTheme.success
        case .cleaning, .returning: .accentColor
        case .paused: DockTheme.warning
        case .idle: .secondary
        case .error: DockTheme.danger
        }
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
