import SwiftUI

/// Bloque de software: versión instalada frente a la última, fecha, cambios y notas.
struct SoftwareSection: View {
    let device: Device

    @Environment(DevicesViewModel.self) private var model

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
            if let version = device.confirmableVersion {
                QuickActionButton(title: "Ya tengo la \(version)", systemImage: "checkmark") {
                    withAnimation(.snappy) { model.markAsUpdated(device.id) }
                }
            }
            if device.coros?.reportedVersion != nil {
                Text("La versión instalada la dice el propio reloj.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
            }
            // Las de COROS se conocen de antemano: sirven aunque no se haya podido leer la versión.
            if let notesURL = device.update?.notesURL ?? device.coros?.releaseNotesURL {
                Link(destination: notesURL) {
                    Label("Ver notas de cambio", systemImage: "arrow.up.right.square")
                        .font(.subheadline.weight(.semibold))
                }
            }
            if let checkedAt = device.update?.checkedAt {
                Text("Comprobado \(checkedAt, format: .relative(presentation: .named))")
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
