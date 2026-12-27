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
                        if let home = device.home {
                            SmartHomeSection(deviceID: deviceID, home: home)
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
        .task {
            // Tuya no avisa de los cambios hechos con el mando o desde otra app: se mira al abrir la ficha.
            if model.device(deviceID)?.type == .smartHome { await model.refresh(deviceID) }
        }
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
            DeviceImage(device)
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
