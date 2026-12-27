import Foundation

extension [Device] {
    /// Qué aparatos de casa hay, qué admiten y cómo están, para revisar uno que Dock no entienda bien. No
    /// lleva la clave ni los identificadores de la cuenta.
    var smartHomeReport: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let data = try? encoder.encode(compactMap(ReportEntry.init))
        return data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}

private struct ReportEntry: Encodable {
    let name: String
    let category: String
    let kind: SmartHomeState.Kind
    let isOnline: Bool
    let lastActivity: Date?
    let values: [String: TuyaValue]
    let properties: [TuyaProperty]

    init?(_ device: Device) {
        guard let home = device.home else { return nil }
        name = device.name
        category = home.category
        kind = home.kind
        isOnline = home.isOnline
        lastActivity = home.lastActivity
        values = home.values
        properties = home.properties
    }
}
