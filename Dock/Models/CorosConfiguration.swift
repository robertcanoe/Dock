import Foundation

/// Relojes COROS que Dock conoce, con su artículo oficial de notas de versión.
enum CorosModel: String, Codable, CaseIterable, Identifiable, Sendable {
    case pace4Pro
    case pace4
    case pacePro
    case pace3
    case pace2
    case apex4
    case apex2Pro
    case apex2
    case vertix4
    case vertix2S
    case vertix2
    case nomad

    var id: Self { self }

    var title: String {
        switch self {
        case .pace4Pro: "PACE 4 Pro"
        case .pace4: "PACE 4"
        case .pacePro: "PACE Pro"
        case .pace3: "PACE 3"
        case .pace2: "PACE 2"
        case .apex4: "APEX 4"
        case .apex2Pro: "APEX 2 Pro"
        case .apex2: "APEX 2"
        case .vertix4: "VERTIX 4"
        case .vertix2S: "VERTIX 2S"
        case .vertix2: "VERTIX 2"
        case .nomad: "NOMAD"
        }
    }

    /// Página de COROS que enlaza las notas de todos sus dispositivos.
    static let releaseNotesIndex = URL(
        string: "https://support.coros.com/hc/en-us/sections/20082056631700-Release-Notes-for-COROS-Devices"
    )

    /// Artículo de *Release Notes* en support.coros.com, o `nil` si hay que indicarlo a mano.
    var releaseNotesURL: URL? {
        articleID.flatMap { URL(string: "https://support.coros.com/hc/en-us/articles/\($0)") }
    }

    private var articleID: Int? {
        switch self {
        case .pace4Pro: 53_824_831_742_100
        case .pace4: 43_894_707_031_060
        case .pacePro: 31_703_165_530_260
        case .pace3: 20_087_694_119_828
        case .pace2: 20_087_835_104_148
        case .apex4: 42_682_214_780_820
        case .apex2Pro: 20_087_492_454_932
        case .apex2: 20_087_491_155_092
        case .vertix4: nil
        case .vertix2S: 29_019_524_935_188
        case .vertix2: 20_087_327_564_820
        case .nomad: 40_454_503_601_300
        }
    }
}

/// Datos propios de un reloj COROS: de dónde sale su firmware y con qué periférico está vinculado.
struct CorosConfiguration: Codable, Hashable, Sendable {
    struct LinkedWatch: Codable, Hashable, Sendable {
        /// Identificador que iOS asigna al reloj; solo sirve en este iPhone.
        let id: UUID
        let name: String
    }

    var model: CorosModel?
    /// Artículo escrito a mano. Tiene prioridad sobre el del modelo.
    var customNotesURL: String?
    var watch: LinkedWatch?
    /// Firmware que ha dicho llevar el propio reloj por Bluetooth. `nil` si no lo publica.
    var reportedVersion: String?

    var releaseNotesURL: URL? {
        guard let customNotesURL else { return model?.releaseNotesURL }
        return Self.validNotesURL(customNotesURL)
    }

    /// Solo se aceptan artículos por HTTPS de la web de COROS: de ahí sale lo que se muestra como oficial.
    static func validNotesURL(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              let host = url.host()?.lowercased(),
              host == "coros.com" || host.hasSuffix(".coros.com")
        else { return nil }
        return url
    }
}
