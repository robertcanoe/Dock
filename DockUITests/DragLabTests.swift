import XCTest

/// Apunta en el registro qué combinaciones de `DragLab` se pueden arrastrar.
final class ADragLabTests: XCTestCase {
    @MainActor
    func testWhichCombinationsCanBeDragged() {
        let app = XCUIApplication()
        app.launchArguments = ["-dragLab", "YES"]
        app.launch()
        let target = app.staticTexts["Destino"], result = app.staticTexts["resultado"]
        XCTAssertTrue(target.waitForExistence(timeout: 30))
        for (name, duration) in [
            ("V1", 1.0), ("V2", 1), ("V3", 1), ("V3", 0.6), ("V4", 1), ("V4", 0.6), ("V5", 1), ("V6", 1), ("V7", 1), ("V8", 1)
        ] {
            let tile = app.descendants(matching: .any)[name].firstMatch
            tile.press(forDuration: duration, thenDragTo: target, withVelocity: .default, thenHoldForDuration: 0.5)
            let isMenuOpen = app.buttons["Opción"].exists
            print("LAB \(name) \(duration) s → \(result.exists ? result.label : "?") · menú \(isMenuOpen ? "abierto" : "cerrado")")
            if isMenuOpen { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.96)).tap() }
            app.buttons["Borrar"].tap()
        }
        let row = app.staticTexts["Fila 2"], before = row.frame.minY
        app.staticTexts["V1"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)), withVelocity: .default,
            thenHoldForDuration: 3
        )
        print("LAB borde → la fila 2 estaba en \(before) y está en \(row.exists ? "\(row.frame.minY)" : "ningún sitio") · \(result.label)")
    }
}
