import SwiftUI
import Testing
import UIKit
@testable import Dock

/// Con los tamaños de accesibilidad, las tarjetas y las filas cambian de disposición.
private let textSizes: [DynamicTypeSize] = [.large, .accessibility3]

/// Monta cada pantalla con los datos de demostración. Un objeto de entorno que falte o un estado
/// imposible hace fallar la prueba en vez de cerrar la app en manos del usuario.
@MainActor
struct ScreenTests {
    private func render(
        _ view: some View, style: UIUserInterfaceStyle = .light, textSize: DynamicTypeSize = .large
    ) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.overrideUserInterfaceStyle = style
        let controller = UIHostingController(rootView: view.dynamicTypeSize(textSize).dockPreview())
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        // Una vuelta del bucle principal para que se ejecuten `onAppear` y las animaciones iniciales.
        RunLoop.main.run(until: .now.addingTimeInterval(0.05))
        #expect(controller.sizeThatFits(in: window.bounds.size).height > 40)
        window.isHidden = true
    }

    @Test(arguments: [UIUserInterfaceStyle.light, .dark], textSizes)
    func mainScreens(style: UIUserInterfaceStyle, textSize: DynamicTypeSize) {
        render(MainTabView(), style: style, textSize: textSize)
        render(NearbyScannerView(), style: style, textSize: textSize)
        render(UpdatesView(), style: style, textSize: textSize)
        render(SearchResultsView(query: "iP"), style: style, textSize: textSize)
        render(SearchResultsView(query: "nada"), style: style, textSize: textSize)
        render(SettingsView(), style: style, textSize: textSize)
        render(AddDeviceSheet(), style: style, textSize: textSize)
    }

    @Test(arguments: DemoData.devices(), textSizes)
    func detailAndForm(device: Device, textSize: DynamicTypeSize) {
        render(DeviceDetailSheet(deviceID: device.id), textSize: textSize)
        render(EditDeviceSheet(device: device), textSize: textSize)
    }

    /// Antes de conectar Smart Life: la invitación en «Casa» y el campo de la clave en Ajustes.
    @Test(arguments: textSizes)
    func smartHomeWithoutAnAccount(textSize: DynamicTypeSize) {
        let model = DevicesViewModel(services: .stub())
        let navigator = Navigator()
        navigator.filter = .home
        render(DeviceGridView().environment(model).environment(navigator), textSize: textSize)
        render(SettingsView().environment(model), textSize: textSize)
    }

    @Test(arguments: SmartHomeState.Kind.allCases, [true, false])
    func smartHomeDevicesInAnyState(kind: SmartHomeState.Kind, isOnline: Bool) throws {
        for var device in DemoData.smartHome() {
            device.home?.kind = kind
            device.home?.isOnline = isOnline
            let home = try #require(device.home)
            render(DeviceCardView(device: device, isOnline: isOnline))
            render(SmartHomeSection(deviceID: device.id, home: home))
            render(SmartHomeSection(deviceID: device.id, home: home.applying(home.turning(on: false) ?? [:])))
        }
    }

    @Test(arguments: DeviceType.allCases)
    func emptyDevicesHaveSomethingToShow(type: DeviceType) {
        let device = Device.draft(type)
        render(DeviceCardView(device: device, issue: "No hay conexión a internet."))
        render(DeviceRowView(device: device))
        render(AddDeviceSheet(prefilled: device))
    }
}
