import SwiftUI

/// Edita un dispositivo de la biblioteca. Nada cambia hasta pulsar «Guardar».
struct EditDeviceSheet: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Device
    @State private var isConfirmingRemoval = false

    init(device: Device) {
        _draft = State(initialValue: device)
    }

    var body: some View {
        NavigationStack {
            DockForm {
                DeviceFormFields(device: $draft)
                Section {
                    Button("Eliminar dispositivo", role: .destructive) { isConfirmingRemoval = true }
                }
            }
            .navigationTitle("Editar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar", action: save)
                        .disabled(draft.formIssue != nil)
                }
            }
            .confirmationDialog(
                "¿Eliminar «\(draft.name)» de Dock?",
                isPresented: $isConfirmingRemoval,
                titleVisibility: .visible
            ) {
                Button("Eliminar", role: .destructive) {
                    model.remove(draft.id)
                    dismiss()
                }
            }
        }
        .interactiveDismissDisabled(draft != model.device(draft.id))
    }

    private func save() {
        model.save(draft)
        dismiss()
        Task { await model.refresh(draft.id) }
    }
}

#Preview {
    EditDeviceSheet(device: DemoData.iPad()).dockPreview()
}
