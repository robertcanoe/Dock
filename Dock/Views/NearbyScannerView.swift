import SwiftUI

/// Pestaña `Nearby`: relojes que se pueden vincular por Bluetooth y equipos de la red local.
struct NearbyScannerView: View {
    @Environment(DevicesViewModel.self) private var model

    @State private var includesAll = false
    /// iOS no dice si ya se ha concedido el permiso de red local, así que se recuerda si se ha usado.
    @AppStorage("hasBrowsedLocalNetwork") private var hasBrowsedLocalNetwork = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeader(title: "Nearby", subtitle: "Relojes y equipos cercanos") {
                    HeaderButton(
                        title: "Buscar de nuevo",
                        systemImage: "arrow.clockwise",
                        isBusy: model.watch.isScanning
                    ) {
                        scan()
                        browse()
                    }
                }
                BluetoothSection(includesAll: $includesAll, onScan: scan)
                LocalNetworkSection(onBrowse: browse)
            }
            .padding(.horizontal, DockTheme.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            // La primera vez se espera a que el usuario pulse «Buscar», para que entienda por qué
            // iOS le pide permiso.
            if !model.watch.wouldAskForPermission { scan() }
            if hasBrowsedLocalNetwork || model.isDemo { browse() }
        }
        .onDisappear {
            model.watch.stopScan()
            model.localNetwork.stop()
        }
        .onChange(of: includesAll) { scan() }
    }

    private func scan() {
        model.watch.startScan(includingAll: includesAll)
    }

    private func browse() {
        if !model.isDemo { hasBrowsedLocalNetwork = true }
        model.localNetwork.start()
    }
}

private struct SectionTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.secondary)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct BluetoothSection: View {
    @Binding var includesAll: Bool
    let onScan: () -> Void

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Bluetooth")
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.watch.status {
        case .idle:
            NoticeCard(
                title: "Encuentra tu reloj",
                message: "Dock lee la batería de tu COROS por Bluetooth. iOS te pedirá permiso para usarlo.",
                artwork: .corosWatch,
                actionTitle: "Buscar relojes",
                action: onScan
            )
        case .starting:
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(40)
        case .poweredOff:
            NoticeCard(
                title: "El Bluetooth está apagado",
                message: "Actívalo en el centro de control para buscar relojes.",
                systemImage: "antenna.radiowaves.left.and.right.slash"
            )
        case .unauthorized:
            NoticeCard(
                title: "Falta el permiso de Bluetooth",
                message: "Dock lo necesita para encontrar tu reloj y leer su batería.",
                systemImage: "hand.raised",
                actionTitle: "Abrir Ajustes"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .unsupported:
            NoticeCard(
                title: "Bluetooth no disponible",
                message: "El simulador no tiene Bluetooth. Activa el modo demo en Ajustes para ver cómo funciona.",
                systemImage: "antenna.radiowaves.left.and.right.slash"
            )
        case .ready:
            results
        }
    }

    @ViewBuilder
    private var results: some View {
        ForEach(model.watch.nearby) { peripheral in
            PeripheralRow(
                peripheral: peripheral,
                linkedDevice: model.linkedDevice(for: peripheral.id),
                connection: model.watch.connection(to: peripheral.id)
            ) {
                withAnimation(.snappy) { model.link(peripheral) }
            }
        }

        if model.watch.nearby.isEmpty {
            if model.watch.isScanning {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Buscando relojes…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .glassCard(padding: 24)
            } else {
                NoticeCard(
                    title: "No se ha encontrado ningún reloj",
                    message: "Acércalo al iPhone y ábrelo en la app de COROS para que se conecte. "
                        + "Si sigue sin salir, muestra todos los dispositivos.",
                    systemImage: "magnifyingglass"
                )
            }
        }

        Toggle(isOn: $includesAll.animation(.snappy)) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Mostrar todos los dispositivos")
                Text("También los que no anuncian su batería")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .glassCard()
    }
}

private struct PeripheralRow: View {
    let peripheral: NearbyPeripheral
    let linkedDevice: Device?
    let connection: WatchConnection
    let onLink: () -> Void

    var body: some View {
        AdaptiveRow {
            if peripheral.isCoros {
                DeviceThumbnail(.corosWatch)
            } else {
                DeviceIcon(symbolName: "dot.radiowaves.right").frame(width: DeviceThumbnail.size.width)
            }
        } content: {
            VStack(alignment: .leading, spacing: 3) {
                Text(peripheral.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        } trailing: {
            trailing
        }
        .glassCard(padding: 14)
    }

    @ViewBuilder
    private var trailing: some View {
        if let linkedDevice {
            switch connection {
            case .connecting:
                ProgressView()
            case .connected:
                if let battery = linkedDevice.battery { BatteryPill(battery: battery) }
            case .disconnected, .outOfRange, .failed:
                Image(systemName: "link")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Vinculado")
            }
        } else if connection == .connecting {
            ProgressView()
        } else {
            Button("Vincular", action: onLink)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
    }

    private var detail: String {
        if case .failed(let message) = connection { return message }
        if let linkedDevice { return "Vinculado a «\(linkedDevice.name)»" }
        var parts: [String] = []
        if peripheral.isConnectedToPhone { parts.append("Conectado al iPhone") }
        if peripheral.hasBatteryService { parts.append("Publica su batería") }
        if let signal = peripheral.signal { parts.append("\(signal) dBm") }
        return parts.joined(separator: " · ")
    }
}

private struct LocalNetworkSection: View {
    let onBrowse: () -> Void

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Red local")
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.localNetwork.status {
        case .idle:
            NoticeCard(
                title: "Encuentra tus ordenadores",
                message: "Dock busca equipos con acceso remoto en tu red. iOS te pedirá permiso para usarla.",
                artwork: .linuxPC,
                actionTitle: "Buscar equipos",
                action: onBrowse
            )
        case .denied:
            NoticeCard(
                title: "Falta el permiso de red local",
                message: "Dock lo necesita para encontrar tus ordenadores.",
                systemImage: "hand.raised",
                actionTitle: "Abrir Ajustes"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .failed:
            NoticeCard(
                title: "No se ha podido buscar en la red",
                message: "Comprueba que estás conectado a una red Wi-Fi.",
                systemImage: "wifi.exclamationmark",
                actionTitle: "Reintentar",
                action: onBrowse
            )
        case .browsing:
            if model.localNetwork.hosts.isEmpty {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Buscando equipos…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .glassCard(padding: 24)
            } else {
                ForEach(model.localNetwork.hosts) { NearbyHostRow(host: $0) }
            }
        }
    }
}

private struct NearbyHostRow: View {
    let host: NearbyHost

    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @State private var isResolving = false

    var body: some View {
        AdaptiveRow {
            DeviceThumbnail(host.likelyKind.artwork)
        } content: {
            VStack(alignment: .leading, spacing: 3) {
                Text(host.name)
                    .font(.headline)
                    .lineLimit(2)
                Text(services)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            Button("Añadir") {
                Task { await add() }
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .opacity(isResolving ? 0 : 1)
            .overlay { if isResolving { ProgressView() } }
            .disabled(isResolving)
        }
        .glassCard(padding: 14)
    }

    private var services: String {
        let kinds = RemoteService.Kind.allCases.filter(host.services.contains)
        return kinds.isEmpty ? "Sin acceso remoto anunciado" : kinds.map(\.title).joined(separator: ", ")
    }

    /// Abre el formulario con lo que ya se sabe del equipo; falta, si acaso, su dirección de Tailscale.
    private func add() async {
        isResolving = true
        defer { isResolving = false }
        let address = await model.localNetwork.resolveAddress(of: host)
        let kinds = RemoteService.Kind.allCases.filter(host.services.contains)

        var device = Device.draft(.computer)
        device.name = host.name
        device.host?.kind = host.likelyKind
        device.host?.localAddress = address
        device.host?.priority = .localFirst
        if !kinds.isEmpty { device.host?.services = kinds.map { RemoteService(kind: $0) } }
        navigator.sheet = .add(device)
    }
}

#Preview {
    NearbyScannerView().background { DockBackground() }.dockPreview()
}
