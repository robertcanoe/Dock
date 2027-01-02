import SwiftUI

/// Acciones rápidas de cada tipo de dispositivo.
struct QuickActionsSection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let host = device.host {
            section {
                RemoteAccessButtons(host: host)
                checkButton("Comprobar conexión")
            }
        } else if device.type == .smartHome {
            section {
                checkButton("Actualizar estado")
                QuickActionButton(title: "Abrir Smart Life", systemImage: "arrow.up.forward.app") {
                    open(app: "smartlife://", storeID: "id1115101477")
                }
            }
        } else if device.type == .vacuum {
            section {
                checkButton("Actualizar estado")
                QuickActionButton(title: "Abrir Dreamehome", systemImage: "arrow.up.forward.app") {
                    open(app: "dreamehome://", storeID: "id1564419343")
                }
                Text("En Dreamehome puedes cambiar el mapa, los ajustes de cada habitación y los horarios.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else if device.type == .starlink {
            section {
                checkButton("Actualizar estado")
                QuickActionButton(title: "Abrir Starlink", systemImage: "arrow.up.forward.app") {
                    open(app: "starlink://", storeID: "id1537177988")
                }
                Text("En la app de Starlink puedes cambiar los ajustes, reiniciarla y medir la velocidad.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else if device.type == .corosWatch || device.updateSource != nil {
            section {
                if device.updateSource != nil { checkButton("Comprobar actualizaciones") }
                if device.type == .corosWatch { watchAction }
            }
        }
    }

    private func section(@ViewBuilder content: () -> some View) -> some View {
        DetailSection(title: "Acciones rápidas", systemImage: "bolt", content: content)
    }

    private func checkButton(_ title: String) -> some View {
        QuickActionButton(title: title, systemImage: "arrow.clockwise", isBusy: model.busy.contains(device.id)) {
            Task { await model.refresh(device.id) }
        }
    }

    /// Ninguna de estas empresas documenta la dirección de su app. Si no responde, su ficha de la App Store tiene
    /// el botón «Abrir».
    private func open(app: String, storeID: String) {
        guard let app = URL(string: app), let store = URL(string: "https://apps.apple.com/app/\(storeID)")
        else { return }
        openURL(app) { accepted in
            if !accepted { openURL(store) }
        }
    }

    @ViewBuilder
    private var watchAction: some View {
        if model.watch.status == .unauthorized {
            QuickActionButton(title: "Permitir Bluetooth en Ajustes", systemImage: "hand.raised") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        } else if let watch = device.coros?.watch {
            QuickActionButton(
                title: "Reconectar reloj",
                systemImage: "dot.radiowaves.left.and.right",
                isBusy: model.watch.connection(to: watch.id) == .connecting
            ) {
                model.watch.reconnect(to: watch.id)
            }
        } else {
            QuickActionButton(title: "Buscar en Nearby", systemImage: "dot.radiowaves.left.and.right") {
                navigator.sheet = nil
                navigator.tab = .nearby
            }
        }
    }
}

/// Un botón por servicio que abre la app instalada para `ssh://`, `vnc://`, `rdp://` o `http://`.
private struct RemoteAccessButtons: View {
    let host: RemoteHost

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var unsupportedService: RemoteService.Kind?

    var body: some View {
        if !host.services.isEmpty {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(host.services) { service in
                    Button { open(service) } label: { label(for: service) }
                        .buttonStyle(PressableStyle())
                }
            }
            .alert(
                "No hay ninguna app para \(unsupportedService?.title ?? "")",
                isPresented: Binding { unsupportedService != nil } set: { if !$0 { unsupportedService = nil } },
                presenting: unsupportedService?.client
            ) { client in
                if let store = URL(string: "https://apps.apple.com/app/id\(String(client.storeID))") {
                    Button("Ver \(client.name)") { openURL(store) }
                }
                Button("Ahora no", role: .cancel) {}
            } message: { client in
                Text("Para entrar en el ordenador hace falta una app que abra este tipo de enlaces, como \(client.name).")
            }
        }
    }

    /// En una fila si caben. Cuatro quedan mejor de dos en dos y, con letra de accesibilidad, de uno en uno.
    private var columns: [GridItem] {
        let count = host.services.count
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : count == 4 ? 2 : count
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: perRow)
    }

    private func open(_ service: RemoteService) {
        guard let url = host.url(for: service) else { return }
        openURL(url) { accepted in
            if !accepted { unsupportedService = service.kind }
        }
    }

    private func label(for service: RemoteService) -> some View {
        let state = host.status?.ports[service.port]

        return VStack(spacing: 5) {
            Image(systemName: service.kind.symbolName)
                .font(.title3.weight(.semibold))
                .frame(height: 24)
            Text(service.kind.title)
                .font(.subheadline.weight(.semibold))
            Text(state?.title ?? "Puerto \(service.port)")
                .font(.caption2)
                .foregroundStyle(state == .open ? DockTheme.success : .secondary)
        }
        .foregroundStyle(.tint)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private extension RemoteService.Kind {
    /// App gratuita que abre estos enlaces, por si no hay ninguna instalada. Los de la web los abre siempre Safari.
    var client: (name: String, storeID: Int)? {
        switch self {
        case .ssh: ("Termius", 549_039_908)
        case .vnc: ("RealVNC Viewer", 352_019_548)
        case .rdp: ("Windows App", 714_464_092)
        case .web: nil
        }
    }
}

private extension HostStatus.PortState {
    var title: String {
        switch self {
        case .open: "Disponible"
        case .closed: "Cerrado"
        case .noResponse: "Sin respuesta"
        }
    }
}
