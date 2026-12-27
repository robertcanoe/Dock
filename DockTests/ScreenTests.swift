import SwiftUI
import Testing
import UIKit
@testable import Dock

/// Monta cada pantalla con los datos de demostración. Un objeto de entorno que falte o un estado
/// imposible hace fallar la prueba en vez de cerrar la app en manos del usuario.
@MainActor
struct ScreenTests {
    private func render(_ view: some View, style: UIUserInterfaceStyle = .light) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.overrideUserInterfaceStyle = style
        let controller = UIHostingController(rootView: view.dockPreview())
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        // Una vuelta del bucle principal para que se ejecuten `onAppear` y las animaciones iniciales.
        RunLoop.main.run(until: .now.addingTimeInterval(0.05))
        #expect(controller.sizeThatFits(in: window.bounds.size).height > 40)
        window.isHidden = true
    }

    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func mainScreens(style: UIUserInterfaceStyle) {
        render(MainTabView(), style: style)
        render(NearbyScannerView(), style: style)
        render(UpdatesView(), style: style)
        render(SearchResultsView(query: "iP"), style: style)
        render(SearchResultsView(query: "nada"), style: style)
        render(SettingsView(), style: style)
        render(AddDeviceSheet(), style: style)
    }

    @Test(arguments: DemoData.devices())
    func detailAndForm(device: Device) {
        render(DeviceDetailSheet(deviceID: device.id))
        render(EditDeviceSheet(device: device))
    }

    @Test(arguments: DeviceType.allCases)
    func emptyDevicesHaveSomethingToShow(type: DeviceType) {
        let device = Device.draft(type)
        render(DeviceCardView(device: device, issue: "No hay conexión a internet."))
        render(DeviceRowView(device: device))
        render(AddDeviceSheet(prefilled: device))
    }
}
