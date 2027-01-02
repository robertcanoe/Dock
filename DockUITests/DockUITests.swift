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

    // MARK: Cambiar de sitio

    @MainActor
    func testDraggingACardChangesItsPlace() {
        let app = launch("-demoMode", "YES", "-libraryLayout", "grid")
        let phone = app.card("Mi iPhone"), pad = app.card("Mi iPad"), watch = app.card("COROS Watch")
        XCTAssertTrue(watch.waitForExistence(timeout: 30))
        let places = [phone, pad, watch].map(\.frame.origin)

        phone.drag(onto: watch)
        // Los de en medio se corren un sitio.
        XCTAssertTrue(phone.settles(at: places[2]), "El iPhone está en \(phone.frame) y no en \(places[2])")
        XCTAssertTrue(pad.settles(at: places[0]), "El iPad está en \(pad.frame) y no en \(places[0])")
        XCTAssertTrue(watch.settles(at: places[1]), "El reloj está en \(watch.frame) y no en \(places[1])")

        // También con un filtro puesto, aunque no se vean todos.
        app.buttons["Casa"].tap()
        let light = app.card("Luz Habitación"), air = app.card("Aire Salón")
        XCTAssertTrue(air.waitForExistence(timeout: 10))
        let first = light.frame.origin
        air.drag(onto: light)
        XCTAssertTrue(air.settles(at: first), "El aire está en \(air.frame) y no en \(first)")
    }

    /// Con la biblioteca de verdad y en lista: se cierra la app, se abre otra vez y sigue igual.
    @MainActor
    func testTheOrderIsKept() {
        let app = launch("-demoMode", "NO", "-libraryLayout", "list")
        let phone = app.card("Mi iPhone"), watch = app.card("COROS PACE 3")
        XCTAssertTrue(watch.waitForExistence(timeout: 30))
        // Si se repite la prueba, el orden ya viene cambiado de la vez anterior.
        let wasFirst = phone.frame.minY < watch.frame.minY
        let place = watch.frame.origin

        phone.drag(onto: watch)
        XCTAssertTrue(phone.settles(at: place), "El iPhone está en \(phone.frame) y no en \(place)")

        app.terminate()
        app.launch()
        XCTAssertTrue(watch.waitForExistence(timeout: 30))
        XCTAssertEqual(phone.frame.minY < watch.frame.minY, !wasFirst)
    }

    /// Con muchos dispositivos no caben todos: al acercarse al borde, la lista tiene que correr sola.
    @MainActor
    func testDraggingToTheEdgeScrolls() {
        let app = launch("-demoMode", "YES", "-libraryLayout", "grid")
        let phone = app.card("Mi iPhone"), watch = app.card("COROS Watch")
        XCTAssertTrue(watch.waitForExistence(timeout: 30))
        let before = watch.frame.minY
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.97))
        phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            .press(forDuration: 1, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 4)
        let after = watch.exists ? watch.frame.minY : -.infinity
        XCTAssertLessThan(after, before - 150, "La biblioteca no se ha movido: el reloj estaba en \(before)")
    }

    /// Mantener pulsada una tarjeta sin moverla no hace nada más: ni la abre ni la cambia de sitio.
    @MainActor
    func testACardStillOpensAndShowsItsMenu() {
        for layout in ["grid", "list"] {
            let app = launch("-demoMode", "YES", "-libraryLayout", layout)
            let watch = app.card("COROS Watch")
            XCTAssertTrue(watch.waitForExistence(timeout: 30))
            let place = watch.frame.origin
            watch.press(forDuration: 1)
            XCTAssertTrue(watch.settles(at: place))
            XCTAssertFalse(app.buttons["Editar"].exists)

            app.buttons["Opciones de COROS Watch"].tap()
            XCTAssertTrue(app.buttons["Comprobar ahora"].waitForExistence(timeout: 10))
            app.buttons["Comprobar ahora"].tap()

            watch.tap()
            XCTAssertTrue(app.buttons["Editar"].waitForExistence(timeout: 10))
        }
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
