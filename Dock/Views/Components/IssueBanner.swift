import SwiftUI

/// Aviso de que la última comprobación ha fallado o de que algo necesita atención.
struct IssueBanner: View {
    let message: String
    var tint = DockTheme.warning
    var systemImage = "exclamationmark.triangle.fill"

    var body: some View {
        Label(message, systemImage: systemImage)
            .font(.footnote.weight(.medium))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
