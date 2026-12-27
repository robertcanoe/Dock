#if DEBUG
import Foundation

extension Navigator {
    /// Abre una pantalla concreta con el argumento de lanzamiento `-screen`, para generar capturas:
    /// `nearby`, `updates`, `settings`, `add` o `detail.<tipo>` (`detail.iPhone`, `detail.computer`…).
    func openLaunchScreen(_ name: String? = UserDefaults.standard.string(forKey: "screen"), devices: [Device]) {
        guard let name else { return }
        if let tab = DockTab(rawValue: name) {
            self.tab = tab
        } else if name == "settings" {
            sheet = .settings
        } else if name == "add" {
            sheet = .add(nil)
        } else if name.hasPrefix("detail."),
                  let type = DeviceType(rawValue: String(name.dropFirst("detail.".count))),
                  let device = devices.first(where: { $0.type == type }) {
            sheet = .detail(device.id)
        }
    }
}
#endif
