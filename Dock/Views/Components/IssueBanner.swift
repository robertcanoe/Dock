import SwiftUI

/// Aviso de que la última comprobación ha fallado.
struct IssueBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote.weight(.medium))
            .foregroundStyle(DockTheme.warning)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(DockTheme.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Aviso general de que faltan datos recientes por no haber internet.
struct OfflineBanner: View {
    @Environment(DevicesViewModel.self) private var model

    var body: some View {
        if model.isOffline {
            IssueBanner(message: "Sin conexión a internet. Se muestran los últimos datos conocidos.")
        }
    }
}

#Preview {
    IssueBanner(message: "No hay conexión a internet.").padding()
}
