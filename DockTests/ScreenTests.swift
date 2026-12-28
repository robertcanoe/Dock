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

    /// Al deslizar, el título no se puede montar con la hora.
    @Test func contentFadesOutUnderTheStatusBar() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let controller = UIHostingController(rootView: MainTabView().dockPreview())
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        func snapshot() -> UIImage {
            window.layoutIfNeeded()
            RunLoop.main.run(until: .now.addingTimeInterval(0.3))
            return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
        }
        _ = snapshot()
        // El iPhone plegable pone la hora a un lado: ahí se simula la barra de los demás.
        if window.safeAreaInsets.top == 0 { controller.additionalSafeAreaInsets.top = 59 }
        let atRest = snapshot()
        let top = controller.view.safeAreaInsets.top
        try #require(top > 0)
        let scrollView = try #require(window.firstScrollView)
        // Lo justo para que el título, que está bajo los botones, quede a la altura de la hora.
        scrollView.contentOffset.y += 120
        let scrolled = snapshot()

        let statusBar = CGRect(x: 0, y: 0, width: window.bounds.width, height: top * 0.75)
        let content = CGRect(x: 0, y: top + 20, width: window.bounds.width, height: 200)
        #expect(atRest.meanDifference(with: scrolled, in: content) > 3, "No se ha deslizado")
        #expect(atRest.meanDifference(with: scrolled, in: statusBar) < 0.5)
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
            render(DeviceCardView(device: device, connection: isOnline ? .online : .offline))
            render(SmartHomeSection(deviceID: device.id, home: home))
            render(SmartHomeSection(deviceID: device.id, home: home.applying(home.turning(on: false) ?? [:])))
        }
    }

    /// Un estado por actividad, más una avería, un aviso y sin conexión.
    @Test(arguments: [
        ["2.1": 13, "3.1": 100, "3.2": 3], ["2.1": 6, "3.1": 40, "3.2": 1], ["2.1": 1, "4.2": 75, "4.3": 51],
        ["2.1": 3], ["2.1": 5], ["2.1": 2], ["2.1": 4], ["2.2": 12], ["2.2": 121], [:]
    ], [true, false])
    func robotsInAnyState(values: [String: Int], isOnline: Bool) throws {
        var device = DemoData.vacuum()
        device.vacuum?.values = values
        device.vacuum?.isOnline = isOnline
        let robot = try #require(device.vacuum)
        render(DeviceCardView(device: device, connection: isOnline ? .online : .offline))
        render(DeviceRowView(device: device))
        render(VacuumSection(deviceID: device.id, robot: robot))
    }

    @Test(arguments: DeviceType.allCases)
    func emptyDevicesHaveSomethingToShow(type: DeviceType) {
        let device = Device.draft(type)
        render(DeviceCardView(device: device, issue: "No hay conexión a internet.", connection: .connecting))
        render(DeviceRowView(device: device))
        render(AddDeviceSheet(prefilled: device))
    }
}

private extension UIView {
    var firstScrollView: UIScrollView? {
        if let scrollView = self as? UIScrollView { return scrollView }
        for subview in subviews {
            if let scrollView = subview.firstScrollView { return scrollView }
        }
        return nil
    }
}

private extension UIImage {
    /// Cuánto cambia de media cada componente de color dentro de una zona, de 0 a 255.
    func meanDifference(with other: UIImage, in area: CGRect) -> Double {
        let (lhs, rhs) = (pixels(in: area), other.pixels(in: area))
        guard !lhs.isEmpty, lhs.count == rhs.count else { return .infinity }
        let total = zip(lhs, rhs).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        return Double(total) / Double(lhs.count)
    }

    private func pixels(in area: CGRect) -> [UInt8] {
        let area = area.applying(CGAffineTransform(scaleX: scale, y: scale)).integral
        guard let image = cgImage?.cropping(to: area) else { return [] }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return bytes
    }
}
