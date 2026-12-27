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
        case .corosWatch: CorosFields(device: $device)
        case .computer: ComputerFields(device: $device)
        case .smartHome: SmartHomeFields(device: $device)
        }
    }
}

private struct SmartHomeFields: View {
    @Binding var device: Device

    var body: some View {
        if let kind = Binding($device.home)?.kind {
            Section {
                Picker("Qué es", selection: kind) {
                    ForEach(SmartHomeState.Kind.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("Decide qué controles se ven. Cámbialo si Dock no ha acertado.")
            }
            Section {
                Toggle("Avisar si se desconecta", isOn: $device.wantsConnectionAlerts)
            } footer: {
                Text("Con una notificación si deja de comunicar con el wifi. Quítalo si sueles cortarle la corriente, "
                    + "como al apagar una lámpara con el interruptor de la pared.")
            }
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
                .listRowBackground(GlassRowBackground())
            }
        }
        .scrollContentBackground(.hidden)
        .background { DockBackground(isDimmed: true) }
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

private struct CorosFields: View {
    @Binding var device: Device

    var body: some View {
        Section {
            Picker("Modelo", selection: coros.model) {
                Text("Otro").tag(CorosModel?.none)
                ForEach(CorosModel.allCases) { Text($0.title).tag(CorosModel?.some($0)) }
            }
            if let version = device.coros?.reportedVersion {
                LabeledContent("Firmware instalado", value: version)
            } else {
                LabeledContent("Firmware instalado") {
                    TextField("3.1908.0", text: $device.installedVersion.orEmpty)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
            }
        } header: {
            Text("Firmware")
        } footer: {
            Text(device.coros?.reportedVersion == nil
                ? "En la app de COROS, entra en Perfil, toca tu reloj y busca la versión de firmware."
                : "La versión la dice el propio reloj cada vez que se conecta.")
        }

        Section {
            TextField("https://support.coros.com/…", text: coros.customNotesURL.orEmpty)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if needsArticle, let index = CorosModel.releaseNotesIndex {
                Link("Buscar el artículo en la web de COROS", destination: index)
            }
        } header: {
            Text(needsArticle ? "Artículo de Release Notes" : "Artículo de Release Notes (opcional)")
        } footer: {
            if hasInvalidURL {
                Text("Tiene que ser una dirección https de coros.com.")
                    .foregroundStyle(DockTheme.danger)
            } else if needsArticle {
                Text("Pega aquí la dirección del artículo de tu reloj para comprobar su firmware.")
            } else {
                Text("Solo si COROS ha cambiado la página de tu modelo.")
            }
        }

        if let watch = device.coros?.watch {
            Section("Bluetooth") {
                LabeledContent("Reloj vinculado", value: watch.name)
                Button("Desvincular", role: .destructive) {
                    device.coros?.watch = nil
                    device.coros?.reportedVersion = nil
                }
            }
        }
    }

    private var coros: Binding<CorosConfiguration> {
        Binding(get: { device.coros ?? CorosConfiguration() }, set: { device.coros = $0 })
    }

    /// Dock no conoce el artículo de este modelo y hay que indicarlo.
    private var needsArticle: Bool { device.coros?.model?.releaseNotesURL == nil }

    private var hasInvalidURL: Bool {
        guard let text = device.coros?.customNotesURL, !text.isEmpty else { return false }
        return CorosConfiguration.validNotesURL(text) == nil
    }
}

private struct ComputerFields: View {
    @Binding var device: Device

    var body: some View {
        Section("Equipo") {
            Picker("Sistema", selection: host.kind) {
                ForEach(RemoteHost.Kind.allCases) { Text($0.title).tag($0) }
            }
            LabeledContent("Usuario") {
                addressField("Opcional", text: host.username.orEmpty)
            }
        }

        Section {
            LabeledContent("Tailscale") {
                addressField("equipo.tailnet.ts.net", text: host.tailscaleAddress.orEmpty)
            }
            LabeledContent("Local") {
                addressField("equipo.local o IP", text: host.localAddress.orEmpty)
            }
            Picker("Prioridad", selection: host.priority) {
                ForEach(RemoteHost.Priority.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Direcciones")
        } footer: {
            Text("Dock prueba primero la ruta preferida y, si no responde, la otra. Con una sola basta.")
        }

        Section {
            ForEach(RemoteService.Kind.allCases) { kind in
                ServiceRow(kind: kind, services: host.services)
            }
        } header: {
            Text("Servicios y puertos")
        } footer: {
            Text("Tendrás un acceso rápido para cada servicio activado.")
        }
    }

    private var host: Binding<RemoteHost> {
        Binding(get: { device.host ?? RemoteHost() }, set: { device.host = $0 })
    }

    private func addressField(_ prompt: String, text: Binding<String>) -> some View {
        TextField(prompt, text: text)
            .multilineTextAlignment(.trailing)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}

private struct ServiceRow: View {
    let kind: RemoteService.Kind
    @Binding var services: [RemoteService]

    var body: some View {
        HStack {
            Label(kind.title, systemImage: kind.symbolName)
            Spacer()
            if let index = services.firstIndex(where: { $0.kind == kind }) {
                TextField("Puerto", value: $services[index].port, format: .number.grouping(.never))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 72)
                    .accessibilityLabel("Puerto de \(kind.title)")
            }
            Toggle(kind.title, isOn: isEnabled)
                .labelsHidden()
        }
    }

    private var isEnabled: Binding<Bool> {
        Binding {
            services.contains { $0.kind == kind }
        } set: { isOn in
            var enabled = services.filter { $0.kind != kind }
            if isOn { enabled.append(RemoteService(kind: kind)) }
            services = RemoteService.Kind.allCases.compactMap { kind in enabled.first { $0.kind == kind } }
        }
    }
}
