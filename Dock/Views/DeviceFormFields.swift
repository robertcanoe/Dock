import SwiftUI

/// Campos editables de un dispositivo, según su tipo.
struct DeviceFormFields: View {
    @Binding var device: Device

    var body: some View {
        Section("Nombre") {
            TextField("Nombre", text: $device.name, prompt: Text(device.type.title))
        }
        switch device.type {
        case .iPhone: LocalDeviceFields(device: device)
        case .iPad: IPadFields(device: $device)
        case .corosWatch, .computer: EmptyView()
        }
    }
}

private struct LocalDeviceFields: View {
    let device: Device

    var body: some View {
        Section {
            LabeledContent("Modelo", value: device.modelName ?? "—")
            LabeledContent("Identificador", value: device.modelIdentifier ?? "—")
            LabeledContent("iOS instalado", value: device.installedVersion ?? "—")
        } footer: {
            Text("Dock lee estos datos directamente del iPhone.")
        }
    }
}

private struct IPadFields: View {
    @Binding var device: Device

    var body: some View {
        Section {
            NavigationLink {
                IPadModelPicker(identifier: $device.modelIdentifier)
            } label: {
                LabeledContent("Modelo", value: device.modelName ?? "Elegir")
            }
            LabeledContent("Identificador") {
                TextField("iPad14,5", text: $device.modelIdentifier.orEmpty)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            LabeledContent("iPadOS instalado") {
                TextField("27.2", text: $device.installedVersion.orEmpty)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numbersAndPunctuation)
            }
        } header: {
            Text("Software")
        } footer: {
            Text("La versión está en el iPad, en Ajustes → General → Información. "
                + "Si tu modelo no sale en la lista, escribe su identificador.")
        }
        .onChange(of: device.modelIdentifier) { _, identifier in
            device.modelName = identifier.flatMap(AppleModelCatalog.iPadName)
        }
    }
}

private struct IPadModelPicker: View {
    @Binding var identifier: String?

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        List {
            ForEach(families) { family in
                Section(family.name) {
                    ForEach(family.models) { row(for: $0) }
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))
            }
        }
        .scrollContentBackground(.hidden)
        .background { DockBackground() }
        .overlay {
            if families.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .searchable(text: $query, prompt: "Modelo o identificador")
        .navigationTitle("Modelo de iPad")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var families: [AppleModelCatalog.Family] {
        guard !query.isEmpty else { return AppleModelCatalog.iPads }
        return AppleModelCatalog.iPads.compactMap { family in
            let models = family.models.filter {
                $0.name.localizedStandardContains(query) || $0.identifier.localizedStandardContains(query)
            }
            return models.isEmpty ? nil : AppleModelCatalog.Family(name: family.name, models: models)
        }
    }

    private func row(for model: AppleModel) -> some View {
        Button {
            identifier = model.identifier
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name)
                        .foregroundStyle(.primary)
                    Text("\(model.connectivity) · \(model.identifier)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if model.identifier == identifier {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(model.identifier == identifier ? .isSelected : [])
    }
}
