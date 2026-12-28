import SwiftUI

/// Añade un dispositivo a la biblioteca. Puede abrirse ya relleno desde `Nearby`.
struct AddDeviceSheet: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Device

    init(prefilled: Device? = nil) {
        _draft = State(initialValue: prefilled ?? .draft(.computer))
    }

    var body: some View {
        NavigationStack {
            DockForm {
                Section {
                    Picker("Tipo", selection: type) {
                        ForEach(availableTypes) { Label($0.title, systemImage: $0.symbolName).tag($0) }
                    }
                } footer: {
                    Text("Las luces, los aires y el robot aspirador se añaden desde Ajustes, con sus cuentas.")
                }
                DeviceFormFields(device: $draft)
            }
            .navigationTitle("Añadir dispositivo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Añadir", action: add)
                        .disabled(draft.formIssue != nil)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    /// El iPhone es siempre este mismo, así que solo se ofrece si se había eliminado. Los aparatos de
    /// casa los traen las cuentas de Smart Life y de Dreamehome.
    private var availableTypes: [DeviceType] {
        DeviceType.allCases.filter { type in
            !type.isFromAccount && (type != .iPhone || !model.devices.contains { $0.type == .iPhone })
        }
    }

    /// Cada tipo tiene sus campos: al cambiarlo se empieza de nuevo y solo se conserva el nombre.
    private var type: Binding<DeviceType> {
        Binding {
            draft.type
        } set: { newType in
            let name = draft.name
            draft = .draft(newType)
            draft.name = name
        }
    }

    private func add() {
        model.save(draft)
        dismiss()
        Task { await model.refresh(draft.id) }
    }
}

#Preview {
    AddDeviceSheet().dockPreview()
}
