import Foundation

/// Modelo de iPad que se puede elegir en el formulario.
struct AppleModel: Identifiable, Hashable, Sendable {
    /// Identificador de hardware: `iPad14,5`.
    let identifier: String
    let name: String
    let connectivity: String

    var id: String { identifier }
}

/// iPads que siguen recibiendo actualizaciones, del más reciente al más antiguo de cada familia.
/// Los modelos que falten se pueden escribir a mano por su identificador.
enum AppleModelCatalog {
    struct Family: Identifiable, Sendable {
        let name: String
        let models: [AppleModel]

        var id: String { name }
    }

    static let iPads: [Family] = [
        Family(name: "iPad Pro", models: [
            pair("iPad Pro 13\" (M5)", "iPad17,3", "iPad17,4"),
            pair("iPad Pro 11\" (M5)", "iPad17,1", "iPad17,2"),
            pair("iPad Pro 13\" (M4)", "iPad16,5", "iPad16,6"),
            pair("iPad Pro 11\" (M4)", "iPad16,3", "iPad16,4"),
            pair("iPad Pro 12,9\" (6.ª gen.)", "iPad14,5", "iPad14,6"),
            pair("iPad Pro 11\" (4.ª gen.)", "iPad14,3", "iPad14,4"),
            pair("iPad Pro 12,9\" (5.ª gen.)", "iPad13,8", "iPad13,10"),
            pair("iPad Pro 11\" (3.ª gen.)", "iPad13,4", "iPad13,6"),
            pair("iPad Pro 12,9\" (4.ª gen.)", "iPad8,11", "iPad8,12"),
            pair("iPad Pro 11\" (2.ª gen.)", "iPad8,9", "iPad8,10"),
            pair("iPad Pro 12,9\" (3.ª gen.)", "iPad8,5", "iPad8,7"),
            pair("iPad Pro 11\" (1.ª gen.)", "iPad8,1", "iPad8,3")
        ].flatMap(\.self)),
        Family(name: "iPad Air", models: [
            pair("iPad Air 13\" (M4)", "iPad16,10", "iPad16,11"),
            pair("iPad Air 11\" (M4)", "iPad16,8", "iPad16,9"),
            pair("iPad Air 13\" (M3)", "iPad15,5", "iPad15,6"),
            pair("iPad Air 11\" (M3)", "iPad15,3", "iPad15,4"),
            pair("iPad Air 13\" (M2)", "iPad14,10", "iPad14,11"),
            pair("iPad Air 11\" (M2)", "iPad14,8", "iPad14,9"),
            pair("iPad Air (5.ª gen.)", "iPad13,16", "iPad13,17"),
            pair("iPad Air (4.ª gen.)", "iPad13,1", "iPad13,2"),
            pair("iPad Air (3.ª gen.)", "iPad11,3", "iPad11,4")
        ].flatMap(\.self)),
        Family(name: "iPad", models: [
            pair("iPad (A16)", "iPad15,7", "iPad15,8"),
            pair("iPad (10.ª gen.)", "iPad13,18", "iPad13,19"),
            pair("iPad (9.ª gen.)", "iPad12,1", "iPad12,2"),
            pair("iPad (8.ª gen.)", "iPad11,6", "iPad11,7"),
            pair("iPad (7.ª gen.)", "iPad7,11", "iPad7,12")
        ].flatMap(\.self)),
        Family(name: "iPad mini", models: [
            pair("iPad mini (A20 Pro)", "iPad19,1", "iPad19,2"),
            pair("iPad mini (A17 Pro)", "iPad16,1", "iPad16,2"),
            pair("iPad mini (6.ª gen.)", "iPad14,1", "iPad14,2"),
            pair("iPad mini (5.ª gen.)", "iPad11,1", "iPad11,2")
        ].flatMap(\.self))
    ]

    static func iPadName(for identifier: String) -> String? {
        iPads.lazy.flatMap(\.models).first { $0.identifier == identifier }?.name
    }

    private static func pair(_ name: String, _ wifi: String, _ cellular: String) -> [AppleModel] {
        [
            AppleModel(identifier: wifi, name: name, connectivity: "Wi-Fi"),
            AppleModel(identifier: cellular, name: name, connectivity: "Wi-Fi + Cellular")
        ]
    }
}
