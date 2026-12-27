import SwiftUI

/// Pestaña `Updates`: resumen de lo que está pendiente de actualizar y lo que ya está al día.
struct UpdatesView: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeader(title: "Updates", subtitle: summary) {
                    HeaderButton(title: "Comprobar todo", systemImage: "arrow.clockwise", isBusy: model.isRefreshing) {
                        Task { await model.refreshAll() }
                    }
                }
                OfflineBanner()
                if model.alerts.permission == .notDetermined {
                    NoticeCard(
                        title: "Entérate cuando salga una nueva",
                        message: "Dock te avisa aunque esté cerrada. Lo mira unas pocas veces al día, sin gastar apenas batería.",
                        systemImage: "bell.badge",
                        actionTitle: "Activar avisos"
                    ) {
                        Task { await model.alerts.requestPermission() }
                    }
                }
                section("Pendientes", devices: model.pendingUpdates)
                section("Al día", devices: tracked.filter { $0.updateStatus == .upToDate })
                section("Sin datos", devices: tracked.filter { $0.updateStatus == .unknown || $0.updateStatus == .notConfigured })
            }
            .padding(.horizontal, DockTheme.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.pullToRefresh() }
    }

    private var tracked: [Device] { model.devices.filter { $0.updateStatus != nil } }

    private var summary: String {
        switch model.pendingUpdates.count {
        case 0: "Nada pendiente"
        case 1: "1 pendiente"
        case let count: "\(count) pendientes"
        }
    }

    @ViewBuilder
    private func section(_ title: String, devices: [Device]) -> some View {
        if !devices.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
                ForEach(devices) { device in
                    Button {
                        navigator.sheet = .detail(device.id)
                    } label: {
                        UpdateRow(device: device)
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }
}

private struct UpdateRow: View {
    let device: Device

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        AdaptiveRow {
            DeviceThumbnail(device.artwork)
        } content: {
            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(versions)
                    .font(.subheadline)
                    .monospacedDigit()
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(device.hasPendingUpdate ? device.status.tint : .secondary)
                if device.hasPendingUpdate, let releaseDate = device.update?.releaseDate {
                    Text("Publicada \(releaseDate, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } trailing: {
            Image(systemName: device.status.symbolName)
                .font(.title3)
                .foregroundStyle(device.status.tint)
                .accessibilityLabel(device.status.title)
        }
        .glassCard(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: DockTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// «iPadOS 27.2 → 27.3.1» si hay actualización; si no, la versión instalada.
    private var versions: String {
        guard let installed = device.installedVersionTitle else { return device.status.title }
        if case .available(let latest) = device.updateStatus { return "\(installed) → \(latest)" }
        return installed
    }
}

#Preview {
    UpdatesView().background { DockBackground() }.dockPreview()
}
