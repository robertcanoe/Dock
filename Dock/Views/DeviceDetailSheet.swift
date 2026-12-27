import SwiftUI

/// Ficha de un dispositivo: batería, software y acciones rápidas.
struct DeviceDetailSheet: View {
    let deviceID: Device.ID

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var editedDevice: Device?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let device = model.device(deviceID) {
                    VStack(spacing: 16) {
                        DetailHeader(device: device)
                        if let issue = model.issues[deviceID] {
                            IssueBanner(message: issue)
                        }
                        if device.updateStatus == .notConfigured {
                            PendingSetupSection(device: device) { editedDevice = device }
                        }
                        if device.type == .corosWatch || device.battery != nil {
                            BatterySection(device: device)
                        }
                        if device.type.softwareName != nil {
                            SoftwareSection(device: device)
                        }
                        if let host = device.host {
                            ConnectivitySection(deviceID: deviceID, host: host)
                        }
                        QuickActionsSection(device: device)
                    }
                    .padding(.horizontal, DockTheme.margin)
                    .padding(.bottom, 32)
                }
            }
            .scrollIndicators(.hidden)
            .background { DockBackground() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Editar", systemImage: "pencil") { editedDevice = model.device(deviceID) }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .sheet(item: $editedDevice) { EditDeviceSheet(device: $0) }
        .onChange(of: model.device(deviceID) == nil) { _, isGone in
            if isGone { dismiss() }
        }
    }
}

/// Invita a completar los datos que faltan para poder comparar versiones.
private struct PendingSetupSection: View {
    let device: Device
    let onConfigure: () -> Void

    var body: some View {
        DetailSection(title: "Falta un paso", systemImage: "slider.horizontal.3") {
            Text("Indica el modelo y la versión instalada para saber si hay una actualización.")
                .font(.subheadline)
            QuickActionButton(title: "Configurar", systemImage: "pencil", action: onConfigure)
        }
    }
}

private struct DetailHeader: View {
    let device: Device

    var body: some View {
        VStack(spacing: 10) {
            DeviceIcon(symbolName: device.symbolName, size: 96)
            VStack(spacing: 3) {
                Text(device.name)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text([device.modelName, device.modelIdentifier].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Label(device.status.title, systemImage: device.status.symbolName)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(device.status.tint)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(device.status.tint.opacity(0.14), in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

private struct BatterySection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Batería", systemImage: device.battery?.symbolName ?? "battery.0percent") {
            if let battery = device.battery {
                HStack(alignment: .firstTextBaseline) {
                    Text(battery.level, format: .percent)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Spacer()
                    if let state = battery.state.title {
                        Text(state)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(battery.tint)
                    }
                }
                BatteryBar(battery: battery)
                Text("Última lectura: \(battery.readAt, format: .relative(presentation: .named))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if device.type == .corosWatch {
                let link = model.linkDescription(for: device)
                Label(link.text, systemImage: link.symbolName)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private extension DevicesViewModel {
    /// Explica en una línea cómo está la conexión con el reloj.
    func linkDescription(for device: Device) -> (text: String, symbolName: String) {
        guard let linked = device.coros?.watch else {
            return ("Sin vincular. Búscalo en Nearby para leer su batería.", "link.badge.plus")
        }
        switch watch.status {
        case .poweredOff:
            return ("El Bluetooth está apagado.", "antenna.radiowaves.left.and.right.slash")
        case .unauthorized:
            return ("Dock no tiene permiso para usar el Bluetooth.", "hand.raised")
        case .unsupported:
            return ("Este dispositivo no tiene Bluetooth.", "antenna.radiowaves.left.and.right.slash")
        case .idle, .starting, .ready:
            break
        }
        return switch watch.connection(to: linked.id) {
        case .connected: ("Conectado por Bluetooth.", "checkmark.circle")
        case .connecting: ("Conectando con el reloj…", "dot.radiowaves.left.and.right")
        case .outOfRange: ("Fuera de alcance. Se conectará cuando esté cerca.", "location.slash")
        case .disconnected: ("Desconectado.", "link")
        case .failed(let message): (message, "exclamationmark.triangle")
        }
    }
}

private struct BatteryBar: View {
    let battery: BatteryInfo

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(battery.tint.opacity(0.16))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(battery.tint.gradient)
                        .frame(width: max(proxy.size.height, proxy.size.width * CGFloat(battery.level) / 100))
                }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }
}

private struct SoftwareSection: View {
    let device: Device

    var body: some View {
        DetailSection(title: device.type.softwareName ?? "Software", systemImage: "square.stack.3d.up") {
            HStack(alignment: .top) {
                version("Instalada", device.installedVersion, tint: .primary)
                Image(systemName: "arrow.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 24)
                    .accessibilityHidden(true)
                version("Disponible", device.update?.latestVersion, tint: device.status.tint)
            }

            if let update = device.update {
                if let releaseDate = update.releaseDate {
                    Label {
                        Text("Publicada el \(releaseDate, format: .dateTime.day().month(.wide).year())")
                    } icon: {
                        Image(systemName: "calendar")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                if !update.highlights.isEmpty {
                    Divider()
                    highlights(update.highlights)
                }
                if let notesURL = update.notesURL {
                    Link(destination: notesURL) {
                        Label("Ver notas de cambio", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                Text("Comprobado \(update.checkedAt, format: .relative(presentation: .named))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func version(_ title: String, _ value: String?, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value ?? "—")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func highlights(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("•").accessibilityHidden(true)
                    Text(item)
                }
            }
        }
        .font(.footnote)
    }
}

private struct QuickActionsSection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @Environment(\.openURL) private var openURL

    var body: some View {
        DetailSection(title: "Acciones rápidas", systemImage: "bolt") {
            if let host = device.host {
                RemoteAccessButtons(host: host)
                QuickActionButton(
                    title: "Comprobar conexión",
                    systemImage: "arrow.clockwise",
                    isBusy: model.busy.contains(device.id)
                ) {
                    Task { await model.refresh(device.id) }
                }
            } else {
                QuickActionButton(
                    title: "Comprobar actualizaciones",
                    systemImage: "arrow.clockwise",
                    isBusy: model.busy.contains(device.id)
                ) {
                    Task { await model.refresh(device.id) }
                }
                if device.type == .corosWatch {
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
                            model.watch.connect(to: watch.id)
                        }
                    } else {
                        QuickActionButton(title: "Buscar en Nearby", systemImage: "dot.radiowaves.left.and.right") {
                            navigator.sheet = nil
                            navigator.tab = .nearby
                        }
                    }
                }
                // El iPhone informa solo de su versión; en los demás la apunta el usuario.
                if device.type != .iPhone, case .available(let version) = device.updateStatus {
                    QuickActionButton(title: "Ya tengo la \(version)", systemImage: "checkmark") {
                        var updated = device
                        updated.installedVersion = version
                        model.save(updated)
                    }
                }
            }
        }
    }
}

/// Rutas de un ordenador: cuál responde, con qué latencia y cuál se prueba primero.
private struct ConnectivitySection: View {
    let deviceID: Device.ID
    let host: RemoteHost

    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        DetailSection(title: "Conexión", systemImage: "network") {
            ForEach(host.endpoints) { row(for: $0, isInUse: host.status?.route == $0.route) }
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

/// Un botón por servicio que abre la app instalada para `ssh://`, `vnc://` o `http://`.
private struct RemoteAccessButtons: View {
    let host: RemoteHost

    @Environment(\.openURL) private var openURL
    @State private var unsupportedService: RemoteService.Kind?

    var body: some View {
        if !host.services.isEmpty {
            HStack(spacing: 10) {
                ForEach(host.services) { service in
                    Button { open(service) } label: { label(for: service) }
                        .buttonStyle(PressableStyle())
                }
            }
            .alert(
                "No hay ninguna app para \(unsupportedService?.title ?? "")",
                isPresented: Binding { unsupportedService != nil } set: { if !$0 { unsupportedService = nil } }
            ) {
                Button("Aceptar") {}
            } message: {
                Text("Instala un cliente \(unsupportedService?.title ?? "") desde la App Store y vuelve a intentarlo.")
            }
        }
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

private extension HostStatus.PortState {
    var title: String {
        switch self {
        case .open: "Disponible"
        case .closed: "Cerrado"
        case .noResponse: "Sin respuesta"
        }
    }
}

#Preview("COROS") {
    DeviceDetailSheet(deviceID: DemoData.watch().id).dockPreview()
}

#Preview("iPhone, oscuro") {
    DeviceDetailSheet(deviceID: DemoData.iPhone().id).dockPreview().preferredColorScheme(.dark)
}
