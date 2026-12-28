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
                        DetailHeader(
                            device: device, status: device.status(issue: model.issues[deviceID]),
                            connection: model.connection(of: device)
                        )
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
                        if let home = device.home {
                            SmartHomeSection(deviceID: deviceID, home: home)
                        }
                        if let robot = device.vacuum {
                            VacuumSection(deviceID: deviceID, robot: robot)
                        }
                        if let dish = device.starlink {
                            StarlinkSection(deviceID: deviceID, dish: dish)
                        }
                        QuickActionsSection(device: device)
                    }
                    .padding(.horizontal, DockTheme.margin)
                    .padding(.bottom, 32)
                }
            }
            .scrollIndicators(.hidden)
            #if DEBUG
            .defaultScrollAnchor(.launchScroll)
            #endif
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
        .task {
            // Las nubes no avisan de los cambios hechos con el mando o desde otra app: se mira al abrir la ficha
            // y, con el robot, cada 20 segundos, porque va cambiando mientras limpia. La antena lleva su propio ritmo.
            guard let type = model.device(deviceID)?.type, type.isAtHome else { return }
            repeat {
                // En su propia tarea: al cerrar la ficha, la consulta termina en vez de contar como un fallo.
                await Task { await model.refresh(deviceID) }.value
                try? await Task.sleep(for: .seconds(20))
            } while type == .vacuum && !Task.isCancelled
        }
        .onChange(of: model.device(deviceID) == nil) { _, isGone in
            if isGone { dismiss() }
        }
    }
}

private extension View {
    /// Cápsula de color para un dato breve.
    func badge(tint: Color) -> some View {
        font(.footnote.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(tint.opacity(0.14), in: Capsule())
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
    let status: DeviceStatus
    let connection: DeviceConnection?

    var body: some View {
        VStack(spacing: 10) {
            DeviceImage(device, isConnected: connection == .online, isScene: true)
                .frame(height: 190)
                .padding(.bottom, 6)
            VStack(spacing: 3) {
                Text(device.name)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if !model.isEmpty {
                    Text(model)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { badges }
                VStack(spacing: 8) { badges }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    @ViewBuilder
    private var badges: some View {
        // En un ordenador, el estado ya es si está conectado. Y el iPhone es este mismo.
        if let connection, connection.title != status.title, device.type != .iPhone {
            ConnectionLabel(connection: connection).badge(tint: connection.textTint)
        }
        if let route = device.starlink?.route, connection == .online {
            Label(route.title, systemImage: route.symbolName).badge(tint: .accentColor)
        } else {
            Label(status.title, systemImage: status.symbolName).badge(tint: status.tint)
        }
    }

    /// Modelo e identificador, salvo lo que ya diga el nombre.
    private var model: String {
        [device.modelName, device.modelIdentifier]
            .compactMap { $0 }
            .filter { $0 != device.name }
            .joined(separator: " · ")
    }
}

#Preview("COROS") {
    DeviceDetailSheet(deviceID: DemoData.watch().id).dockPreview()
}

#Preview("iPhone, oscuro") {
    DeviceDetailSheet(deviceID: DemoData.iPhone().id).dockPreview().preferredColorScheme(.dark)
}
