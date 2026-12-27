import Foundation

/// Archivo de iCloud Drive en el que un atajo del iPad apunta su batería.
///
/// iOS no deja leer la batería de otro dispositivo. Así no hay que instalar nada en el iPad ni dejar
/// nada en marcha: el atajo dura un instante y Dock solo lee el archivo al abrirse.
struct BatteryFile: Codable, Hashable, Sendable {
    /// Nombre que proponen las instrucciones.
    static let suggestedName = "dock-ipad.txt"

    let name: String
    /// Permiso para volver a leerlo, que iOS concede cuando el usuario lo elige.
    let bookmark: Data

    /// Nivel apuntado en el texto: el primer número de la última línea. El atajo añade una línea cada
    /// vez, y el nivel puede llegar con decimales.
    static func level(in text: String) -> Int? {
        guard let line = text.split(whereSeparator: \.isNewline).last(where: { !$0.allSatisfy(\.isWhitespace) }),
              let number = line.firstMatch(of: /\d+(?:[.,]\d+)?/),
              let level = Double(number.output.replacing(",", with: "."))?.rounded(),
              (0...100).contains(level)
        else { return nil }
        return Int(level)
    }
}
