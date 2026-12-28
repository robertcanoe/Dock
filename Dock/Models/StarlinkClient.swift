import Foundation

/// Aparato conectado al router de Starlink.
struct StarlinkClient: Identifiable, Hashable, Sendable {
    enum Link: Int, Sendable {
        case cable = 1
        case band2 = 2
        case band5 = 3
        case band5High = 4

        var title: String {
            switch self {
            case .cable: "Por cable"
            case .band2: "2,4 GHz"
            case .band5, .band5High: "5 GHz"
            }
        }
    }

    let id: String
    let name: String
    var link: Link?
    /// Fuerza con la que el router lo oye, en dBm: cuanto más cerca de 0, mejor.
    var signal: Double?
    /// Lo que está bajando y subiendo ahora, en bits por segundo.
    var download = 0.0
    var upload = 0.0
    /// Se le ha quitado internet desde la app de Starlink.
    var isPaused = false

    var traffic: Double { download + upload }
}

extension StarlinkClient {
    /// `nil` si es el propio router o uno de los que repiten su wifi.
    init?(_ message: ProtobufMessage) {
        guard ![2, 3].contains(message.integer(14)) else { return nil }
        let address = message.text(2) ?? message.text(3)
        let number = message.integer(43).map(String.init)
        // El router tapa parte de la dirección, así que dos aparatos de la misma marca pueden tener la misma.
        id = [address, number].compactMap(\.self).joined(separator: "#")
        name = [message.text(31), message.text(1)].compactMap(\.self).first { !$0.isEmpty } ?? "Sin nombre"
        link = message.integer(9).flatMap(Link.init)
        signal = link == .cable ? nil : message.decimal(4).flatMap { $0 < 0 ? $0 : nil }
        download = (message.message(5)?.decimal(18) ?? 0) * 1e6
        upload = (message.message(6)?.decimal(13) ?? 0) * 1e6
        isPaused = message.flag(42)
    }

    /// Lista que da el router, con los que más están usando la conexión primero.
    static func list(in answer: ProtobufMessage) -> [StarlinkClient] {
        answer.messages(1).compactMap(Self.init).sorted { first, second in
            guard first.traffic == second.traffic else { return first.traffic > second.traffic }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        }
    }
}
