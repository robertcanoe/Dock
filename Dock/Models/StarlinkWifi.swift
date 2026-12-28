import Foundation

/// Wifi de Starlink: cómo se llama, qué routers lo dan y qué hay conectado.
struct StarlinkWifi: Hashable, Sendable {
    /// Una sola o, si cada banda tiene su nombre, varias.
    var networks: [StarlinkNetwork] = []
    /// El principal, primero.
    var routers: [StarlinkRouter] = []
    /// Los que más están usando la conexión, primero.
    var clients: [StarlinkClient] = []

    /// Router al que está conectado un aparato, si hay más de uno.
    func router(of client: StarlinkClient) -> StarlinkRouter? {
        routers.count > 1 ? routers.first { $0.address != nil && $0.address == client.router } : nil
    }

    /// Red a la que está conectado un aparato, si hay más de una.
    func network(of client: StarlinkClient) -> StarlinkNetwork? {
        networks.count > 1 ? networks.first { network in client.link.map(network.links.contains) == true } : nil
    }

    func clients(in network: StarlinkNetwork) -> Int {
        clients.count { client in client.link.map(network.links.contains) == true }
    }

    func clients(of router: StarlinkRouter) -> Int {
        routers.count > 1 ? clients.count { $0.router == router.address } : clients.count
    }
}

/// Nombre con el que se ve el wifi y bandas en las que se emite.
struct StarlinkNetwork: Hashable, Sendable {
    let name: String
    var links: [StarlinkLink]
}

/// Router de Starlink: el principal o uno de los que extienden su wifi (mesh).
struct StarlinkRouter: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let isMain: Bool
    /// Con la que lo nombran los aparatos que tiene conectados.
    var address: String?
    /// Está emparejado, pero ahora no contesta.
    var isMissing = false
    /// Cómo llega al principal.
    var link: StarlinkLink?
    /// Fuerza con la que el principal lo oye, en dBm.
    var signal: Double?
}

/// Aparato conectado al router de Starlink.
struct StarlinkClient: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    var link: StarlinkLink?
    /// Fuerza con la que el router lo oye, en dBm: cuanto más cerca de 0, mejor.
    var signal: Double?
    /// Lo que está bajando y subiendo ahora, en bits por segundo.
    var download = 0.0
    var upload = 0.0
    /// Se le ha quitado internet desde la app de Starlink.
    var isPaused = false
    /// Dirección del router que le da el wifi.
    var router: String?

    var traffic: Double { download + upload }
}

/// Por dónde llega algo al router.
enum StarlinkLink: Int, Sendable {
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

// MARK: - Respuestas del router

extension StarlinkWifi {
    /// `config` son los ajustes del router, de donde solo se leen los nombres: el de cada red y el de cada router.
    init(clients answer: ProtobufMessage, config: ProtobufMessage?) {
        let found = answer.messages(1)
        // 2 y 3 son los routers que repiten el wifi y el principal; los demás son aparatos.
        let live = found.filter { [2, 3].contains($0.integer(14)) }
        let config = config?.message(1)
        let paired = (config?.messages(33) ?? []).compactMap { node in
            node.text(1).map { (id: $0, name: node.message(2)?.text(1) ?? "") }
        }
        routers = live.map { node in
            StarlinkRouter(node, savedName: paired.first { $0.id == node.text(15) }?.name)
        }
        let seen = Set(routers.map(\.id))
        routers += paired.filter { !seen.contains($0.id) }.map { node in
            let name = node.name.isEmpty ? "Router mesh" : node.name
            return StarlinkRouter(id: node.id, name: name, isMain: false, isMissing: true)
        }
        // El principal, los que extienden su wifi y, al final, los que no contestan.
        func rank(_ router: StarlinkRouter) -> Int { router.isMain ? 0 : router.isMissing ? 2 : 1 }
        routers.sort { (rank($0), $0.name) < (rank($1), $1.name) }

        clients = found.compactMap(StarlinkClient.init).sorted { first, second in
            guard first.traffic == second.traffic else { return first.traffic > second.traffic }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        }
        // Las redes de invitados y las internas no son la de casa.
        let home = config?.messages(1100).first { !$0.flag(1009) && !$0.flag(1013) }
        networks = StarlinkNetwork.list(in: home?.messages(1007) ?? [])
    }
}

private extension StarlinkNetwork {
    /// Aquí las bandas llevan otros números que en los aparatos.
    static let links: [Int: StarlinkLink] = [2: .band2, 5: .band5, 6: .band5High]

    /// Cada banda se anuncia por su lado; las que tienen el mismo nombre son la misma red.
    static func list(in announcements: [ProtobufMessage]) -> [StarlinkNetwork] {
        var networks: [StarlinkNetwork] = []
        for announcement in announcements where !announcement.flag(1013) {
            guard let name = announcement.text(1005), !name.isEmpty else { continue }
            let link = announcement.integer(1011).flatMap { links[$0] }
            if let index = networks.firstIndex(where: { $0.name == name }) {
                networks[index].links += [link].compactMap(\.self)
            } else {
                networks.append(StarlinkNetwork(name: name, links: [link].compactMap(\.self)))
            }
        }
        return networks.sorted { ($0.links.first?.rawValue ?? 0) < ($1.links.first?.rawValue ?? 0) }
    }
}

private extension StarlinkRouter {
    init(_ message: ProtobufMessage, savedName: String?) {
        let isMain = message.integer(14) == 3
        let names = [savedName, message.text(31)].compactMap(\.self).filter { !$0.isEmpty }
        id = message.text(15) ?? message.text(2) ?? "router"
        name = names.first ?? (isMain ? "Router principal" : "Router mesh")
        self.isMain = isMain
        address = message.text(2)
        link = isMain ? nil : message.integer(9).flatMap(StarlinkLink.init)
        signal = message.wifiSignal
    }
}

private extension StarlinkClient {
    /// `nil` si es un router.
    init?(_ message: ProtobufMessage) {
        guard ![2, 3].contains(message.integer(14)) else { return nil }
        // El router tapa parte de la dirección, así que dos aparatos de la misma marca pueden tener la misma.
        id = [message.text(2) ?? message.text(3), message.integer(43).map(String.init)]
            .compactMap(\.self).joined(separator: "#")
        name = [message.text(31), message.text(1)].compactMap(\.self).first { !$0.isEmpty } ?? "Sin nombre"
        link = message.integer(9).flatMap(StarlinkLink.init)
        signal = message.wifiSignal
        download = (message.message(5)?.decimal(18) ?? 0) * 1e6
        upload = (message.message(6)?.decimal(13) ?? 0) * 1e6
        isPaused = message.flag(42)
        router = message.text(13)
    }
}

private extension ProtobufMessage {
    /// Por cable no hay señal que medir.
    var wifiSignal: Double? { integer(9) == 1 ? nil : decimal(4).flatMap { $0 < 0 ? $0 : nil } }
}
