import SwiftUI

/// Ficha de un dispositivo: batería, software y acciones rápidas.
struct DeviceDetailSheet: View {
    let deviceID: Device.ID

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if let device = model.device(deviceID) {
                    VStack(spacing: 16) {
                        DetailHeader(device: device)
                        if let battery = device.battery {
                            BatterySection(battery: battery)
                        }
                        if device.type.softwareName != nil {
                            SoftwareSection(device: device)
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
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct DetailHeader: View {
    let device: Device

    var body: some View {
        VStack(spacing: 10) {
            DeviceIcon(symbolName: device.type.symbolName, size: 96)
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
    let battery: BatteryInfo

    var body: some View {
        DetailSection(title: "Batería", systemImage: battery.symbolName) {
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

    var body: some View {
        if device.type.softwareName != nil {
            DetailSection(title: "Acciones rápidas", systemImage: "bolt") {
                QuickActionButton(
                    title: "Comprobar actualizaciones",
                    systemImage: "arrow.clockwise",
                    isBusy: model.isRefreshing
                ) {
                    Task { await model.refreshAll() }
                }
            }
        }
    }
}

#Preview("COROS") {
    DeviceDetailSheet(deviceID: DemoData.watch().id).dockPreview()
}

#Preview("iPhone, oscuro") {
    DeviceDetailSheet(deviceID: DemoData.iPhone().id).dockPreview().preferredColorScheme(.dark)
}
