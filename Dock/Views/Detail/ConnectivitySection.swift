import SwiftUI

/// Rutas de un ordenador: cuál responde, con qué latencia y cuál se prueba primero.
struct ConnectivitySection: View {
    let deviceID: Device.ID
    let host: RemoteHost

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Conexión", systemImage: "network") {
            ForEach(host.endpoints) { row(for: $0, isInUse: host.status?.route == $0.route) }
            if host.isTailscaleSilent {
                Text("Tailscale no contesta. Comprueba que está conectado en este iPhone y en el ordenador.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if host.endpoints.count > 1 {
                Picker("Prioridad", selection: priority) {
                    ForEach(RemoteHost.Priority.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if let checkedAt = host.status?.checkedAt {
                Text("Comprobado \(checkedAt, format: .relative(presentation: .named))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func row(for endpoint: RemoteHost.Endpoint, isInUse: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isInUse ? "checkmark.circle.fill" : "circle.dotted")
                .foregroundStyle(isInUse ? DockTheme.success : .secondary)
                .accessibilityLabel(isInUse ? "En uso" : "Sin usar")
            VStack(alignment: .leading, spacing: 1) {
                Text(endpoint.route.title)
                    .font(.subheadline.weight(.semibold))
                Text(endpoint.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            if isInUse, let latency = host.status?.latencyTitle {
                Text(latency)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var priority: Binding<RemoteHost.Priority> {
        Binding(get: { host.priority }, set: { priority in Task { await model.setPriority(priority, for: deviceID) } })
    }
}
