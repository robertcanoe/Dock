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
    /// Parte de la ficha que se ve al abrirla: arriba o, en las capturas, donde diga el argumento `-scroll`, de 0 a 1.
    static var launchScroll: UnitPoint { UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "scroll")) }
}
#endif
