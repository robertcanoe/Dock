import XCTest

/// Toques y gestos de verdad en el simulador. Ven lo que no pueden ver los demás tests, que montan cada pantalla por
/// su cuenta: que un botón abre lo suyo, que no se cierra solo y que se puede arrastrar.
final class DockUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    @MainActor
    func testACardStillOpensAndShowsItsMenu() {
        let app = launch("-demoMode", "YES", "-libraryLayout", "grid")
        let watch = app.card("COROS Watch")
        XCTAssertTrue(watch.waitForExistence(timeout: 30))
        watch.press(forDuration: 1.2)
        let check = app.buttons["Comprobar ahora"]
        XCTAssertTrue(check.waitForExistence(timeout: 10))
        check.tap()

        watch.tap()
        XCTAssertTrue(app.buttons["Editar"].waitForExistence(timeout: 10))
    }

    // MARK: Mapa del robot

    /// Se toca una habitación en el mapa y se limpia solo esa.
    @MainActor
    func testOnlyOneRoomIsCleaned() {
        let app = launch("-demoMode", "YES", "-screen", "detail.vacuum", "-rooms", "1")
        // El salón viene ya elegido: se cambia por el baño.
        let bathroom = app.buttons["Baño"]
        XCTAssertTrue(bathroom.waitForExistence(timeout: 30))
        app.buttons["Salón"].tap()
        XCTAssertTrue(app.buttons["Toca una habitación"].waitForExistence(timeout: 5))
        bathroom.tap()
        app.buttons["Limpiar Baño"].tap()
        XCTAssertTrue(app.staticTexts["Limpiando: Baño"].waitForExistence(timeout: 10))
    }

    // MARK: Ventanas

    /// La ventana para entrar en Starlink se cerraba sola al instante.
    @MainActor
    func testTheStarlinkSignInStaysOpen() {
        // Con una dirección que no existe: las pruebas no salen a internet.
        let app = launch("-demoMode", "NO", "-screen", "settings", "-row", "starlink", "-signInAddress", "ninguna")
        let signIn = app.buttons["Iniciar sesión en Starlink"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 30))
        signIn.tap()
        let title = app.staticTexts["Tu cuenta de Starlink"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(title.exists)
    }

    /// En el simulador no hay ninguna app para RDP, así que se ofrece una. Si el enlace no valiera, no pasaría nada.
    @MainActor
    func testRDPOffersAnAppIfThereIsNone() {
        let app = launch("-demoMode", "YES", "-screen", "detail.computer")
        let rdp = app.card("RDP")
        XCTAssertTrue(rdp.waitForExistence(timeout: 30))
        rdp.tap()
        XCTAssertTrue(app.buttons["Ver Windows App"].waitForExistence(timeout: 10))
    }
}

private extension XCUIApplication {
    /// Botón que se lee empezando por un nombre. Después dice su batería o cómo está.
    func card(_ name: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }
}

private extension XCUIElement {
    func drag(onto other: XCUIElement) {
        press(forDuration: 1, thenDragTo: other, withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    /// Espera a que termine la animación.
    func settles(at place: CGPoint) -> Bool {
        for _ in 0..<20 {
            if abs(frame.minX - place.x) < 2, abs(frame.minY - place.y) < 2 { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }
}
