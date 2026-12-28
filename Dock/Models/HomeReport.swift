import Foundation

/// Informes para revisar un aparato de casa que Dock no entienda bien. No llevan claves ni sesiones, ni los
/// identificadores de la cuenta.
extension [Device] {
    /// Aparatos de Smart Life: qué son, qué admiten y cómo están.
    var smartHomeReport: String {
        Self.report(compactMap { device in
            device.home.map { home in
                SmartHomeEntry(
                    name: device.name, category: home.category, kind: home.kind, isOnline: home.isOnline,
                    values: home.values, properties: home.properties
                )
            }
        })
    }

    /// Robots: su modelo y el valor de cada propiedad.
    var vacuumReport: String {
        Self.report(compactMap { device in
            device.vacuum.map { robot in
                VacuumEntry(name: device.name, model: robot.model, isOnline: robot.isOnline, values: robot.values)
            }
        })
    }

    private static func report(_ entries: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(entries)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}

private struct SmartHomeEntry: Encodable {
    let name: String
    let category: String
    let kind: SmartHomeState.Kind
    let isOnline: Bool
    let values: [String: JSONValue]
    let properties: [TuyaProperty]
}

private struct VacuumEntry: Encodable {
    let name: String
    let model: String
    let isOnline: Bool
    let values: [String: Int]
}
