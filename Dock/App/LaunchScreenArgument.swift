#if DEBUG
import SwiftUI

extension Navigator {
    /// Abre una pantalla concreta con el argumento de lanzamiento `-screen`, para generar capturas:
    /// `nearby`, `updates`, `search`, `settings`, `add`, `home` (los aparatos de casa) o `detail.<tipo>`,
    /// con un tipo de dispositivo (`detail.iPhone`…) o de aparato de casa (`detail.light`…).
    func openLaunchScreen(_ name: String? = UserDefaults.standard.string(forKey: "screen"), devices: [Device]) {
        guard let name else { return }
        if let tab = DockTab(rawValue: name) {
            self.tab = tab
        } else if name == "search" {
            query = "iP"
        } else if name == "home" {
            filter = .home
        } else if name == "settings" {
            sheet = .settings
        } else if name == "add" {
            sheet = .add(nil)
        } else if name.hasPrefix("detail.") {
            let type = name.dropFirst("detail.".count)
            let device = devices.first { $0.type.rawValue == type || $0.home?.kind.rawValue ?? "" == type }
            if let device { sheet = .detail(device.id) }
        }
    }
}

extension UnitPoint {
    /// Altura por la que se abre una pantalla: arriba o, en las capturas, la que diga el argumento `-scroll`, de 0 a 1.
    static var launchScroll: UnitPoint { UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "scroll")) }
}

extension StarlinkSignInPage {
    /// Otra dirección en la que entrar, con el argumento `-signInAddress`: las pruebas no salen a internet.
    static var launchAddress: String? { UserDefaults.standard.string(forKey: "signInAddress") }
}

extension ScrollViewProxy {
    /// Baja un formulario hasta la fila que diga el argumento `-row`.
    @MainActor
    func openLaunchRow() async {
        guard let row = UserDefaults.standard.string(forKey: "row") else { return }
        try? await Task.sleep(for: .seconds(0.6))
        scrollTo(row, anchor: .bottom)
    }
}
#endif
