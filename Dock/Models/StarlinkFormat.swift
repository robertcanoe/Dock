import Foundation

/// Cantidades de la conexión, con la unidad en la que mejor se leen.
extension Double {
    /// Bits por segundo: «124 Mb/s», «8,9 Mb/s» o «490 kb/s».
    func bitRate(locale: Locale = .autoupdatingCurrent) -> (value: String, unit: String) {
        let (amount, unit) = switch self {
        case 1e9...: (self / 1e9, "Gb/s")
        case 1e6...: (self / 1e6, "Mb/s")
        default: (self / 1e3, "kb/s")
        }
        let digits = amount < 10 && self >= 1e6 ? 1 : 0
        return (amount.formatted(.number.precision(.fractionLength(0...digits)).locale(locale)), unit)
    }

    /// Gigas: «412,6 GB» o «1,2 TB».
    func gigabytes(locale: Locale = .autoupdatingCurrent) -> String {
        let (amount, unit) = self >= 1000 ? (self / 1000, "TB") : (self, "GB")
        return amount.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + "\u{00A0}" + unit
    }

    /// Una parte de 0 a 1: «0,4 %». Lo que no llega a una décima se redondea a cero.
    func share(locale: Locale = .autoupdatingCurrent) -> String {
        formatted(.percent.precision(.fractionLength(0...1)).locale(locale))
    }

    /// Segundos: «3 s», «12 min» o «9 días y 4 h», con las dos unidades más grandes.
    func duration(locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(rounded()).formatted(
            .units(allowed: [.days, .hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2).locale(locale)
        )
    }
}

extension StarlinkStatus.Update {
    /// «Al día», «Descargando, 45 %»…
    func title(locale: Locale = .autoupdatingCurrent) -> String {
        let share = progress.map { ", " + $0.formatted(.percent.precision(.fractionLength(0)).locale(locale)) } ?? ""
        return switch phase {
        case .idle: "Al día"
        case .fetching: "Descargando\(share)"
        case .preCheck, .writing, .postCheck: "Instalando\(share)"
        case .rebootRequired: rebootHour.map { "Se estrena a las \($0):00" } ?? "Se estrena al reiniciarse"
        case .disabled: "Desactivadas"
        case .faulted: "Ha fallado"
        case .unknown: "—"
        }
    }
}

extension Double {
    /// Fuerza de una señal en dBm, de 0 a 1, para dibujarla. Por debajo de −80 apenas funciona.
    var signalStrength: Double { min(1, max(0.1, (self + 85) / 35)) }
}

extension StarlinkClient {
    /// Dibujo que le toca según su nombre, que es la única pista de lo que es.
    var icon: String {
        let words = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
        let match = Self.icons.first { icon in
            // Las palabras cortas tienen que ser esa; de las largas basta el principio.
            icon.names.contains { name in words.contains { name.count < 4 ? $0 == name : $0.hasPrefix(name) } }
        }
        return match?.icon ?? (link == .cable ? "cable.connector" : "dot.radiowaves.right")
    }

    static let icons: [(names: [String], icon: String)] = [
        (["watch", "reloj"], "applewatch"),
        (["ipad", "tablet", "kindle"], "ipad"),
        (["macbook", "laptop", "portatil", "notebook"], "laptopcomputer"),
        (["iphone", "android", "galaxy", "pixel", "movil", "xiaomi", "redmi", "phone"], "iphone"),
        (["tv", "tele", "chromecast", "roku", "bravia", "webos", "appletv"], "tv"),
        (["playstation", "ps4", "ps5", "xbox", "nintendo", "consola"], "gamecontroller"),
        (["pc", "mac", "imac", "desktop", "ubuntu", "linux", "windows", "ordenador"], "desktopcomputer"),
        (["raspberry", "raspberrypi", "server", "servidor", "nas"], "server.rack"),
        (["echo", "alexa", "homepod", "sonos", "altavoz"], "hifispeaker"),
        (["luz", "luces", "light", "lamp", "lampara", "bulb", "bombilla"], "lightbulb"),
        (["aire", "daikin", "midea", "climate"], "air.conditioner.horizontal"),
        (["conga", "robot", "dreame", "roomba", "roborock", "vacuum"], "circle.circle"),
        (["timbre", "doorbell", "ring", "chime"], "bell"),
        (["cam", "camera", "camara"], "video"),
        (["printer", "impresora", "epson", "canon", "hp"], "printer")
    ]
}
