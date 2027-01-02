import Foundation

/// Mapa de la casa que ha hecho un robot: las habitaciones, la base, dónde está y por dónde ha ido.
///
/// Ya viene girado como en Dreamehome. Las posiciones van en casillas, desde la esquina de arriba a la izquierda.
struct VacuumMap: Equatable, Sendable {
    struct Position: Hashable, Sendable {
        var x: Double
        var y: Double
    }

    struct Room: Identifiable, Hashable, Sendable {
        let id: Int
        /// Nombre que le ha puesto el usuario en Dreamehome.
        var customName: String?
        var kind: RoomKind?
        /// Para distinguir las de la misma clase: la segunda lleva un 1.
        var index = 0
        /// Del 0 al 3. Las que se tocan no comparten color.
        var color = 0
        /// Dónde escribir su nombre: el punto más apartado de las paredes.
        var center: Position
        /// Casillas que ocupa de lado a lado.
        var width: Double
        /// En metros cuadrados.
        var area: Double
        /// Cómo se limpia, si en Dreamehome cada habitación tiene sus propios ajustes.
        var settings: RoomSettings?
    }

    struct RoomSettings: Hashable, Sendable {
        var suction: Int
        var water: Int
        /// Pasadas.
        var times: Int
    }

    /// Valores de las casillas que no son de ninguna habitación. Del 1 al 63 es el número de la suya.
    static let outside: UInt8 = 0
    static let floor: UInt8 = 254
    static let wall: UInt8 = 255

    let width: Int
    let height: Int
    /// Por filas, de arriba abajo.
    let cells: [UInt8]
    let rooms: [Room]
    var base: Position?
    var robot: Position?
    /// Tramos del recorrido de la limpieza en marcha o, si no la hay, de la última.
    var path: [[Position]] = []
    /// Habitaciones de esa limpieza, si no es de toda la casa.
    var activeRooms: Set<Room.ID> = []

    subscript(x: Int, y: Int) -> UInt8 {
        (0..<width).contains(x) && (0..<height).contains(y) ? cells[y * width + x] : Self.outside
    }

    /// Habitación que hay en un punto. Entre los muebles vale la que esté más cerca: el dedo no es tan preciso.
    func room(at position: Position) -> Room? {
        guard position.x.isFinite, position.y.isFinite else { return nil }
        let x = Int(position.x.rounded(.down)), y = Int(position.y.rounded(.down))
        for distance in 0...6 {
            for dy in -distance...distance {
                for dx in -distance...distance where max(abs(dx), abs(dy)) == distance {
                    if let room = rooms.first(where: { $0.id == Int(self[x + dx, y + dy]) }) { return room }
                }
            }
        }
        return nil
    }
}

/// Clase de una habitación, con el número que tiene en Dreamehome.
enum RoomKind: Int, CaseIterable, Sendable {
    case livingRoom = 1, mainBedroom, study, kitchen, diningRoom, bathroom, balcony, corridor, laundry, closet
    case meetingRoom, office, gym, playroom, bedroom

    var title: String {
        switch self {
        case .livingRoom: "Salón"
        case .mainBedroom, .bedroom: "Dormitorio"
        case .study: "Estudio"
        case .kitchen: "Cocina"
        case .diningRoom: "Comedor"
        case .bathroom: "Baño"
        case .balcony: "Balcón"
        case .corridor: "Pasillo"
        case .laundry: "Lavadero"
        case .closet: "Vestidor"
        case .meetingRoom: "Sala de reuniones"
        case .office: "Oficina"
        case .gym: "Gimnasio"
        case .playroom: "Sala de juegos"
        }
    }

    var symbolName: String {
        switch self {
        case .livingRoom: "sofa.fill"
        case .mainBedroom, .bedroom: "bed.double.fill"
        case .study: "books.vertical.fill"
        case .kitchen: "frying.pan.fill"
        case .diningRoom: "fork.knife"
        case .bathroom: "toilet.fill"
        case .balcony: "sun.max.fill"
        case .corridor: "door.left.hand.open"
        case .laundry: "washer.fill"
        case .closet: "tshirt.fill"
        case .meetingRoom: "person.3.fill"
        case .office: "desktopcomputer"
        case .gym: "dumbbell.fill"
        case .playroom: "gamecontroller.fill"
        }
    }
}

extension VacuumMap.Room {
    var name: String {
        if let customName {
            // Escrito todo en mayúsculas desentona con los demás.
            let isShouting = customName.count > 3 && customName == customName.uppercased()
            return isShouting ? customName.capitalized : customName
        }
        guard let kind else { return "Habitación \(id)" }
        return index > 0 ? "\(kind.title) \(index + 1)" : kind.title
    }
}
