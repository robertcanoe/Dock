import Foundation
import Testing
@testable import Dock

/// Un mapa como los que manda el robot, con una letra por casilla y la primera fila arriba.
struct MapFile {
    /// Por defecto, dos habitaciones: una pequeña arriba y otra con forma de L.
    var rows = [
        "..........",
        ".########.",
        ".#11#222#.",
        ".#11#222#.",
        ".#11#222#.",
        ".#222222#.",
        ".#222222#.",
        ".########.",
        ".........."
    ]
    var identifier = 1
    var robot = (x: 32767, y: 32767)
    var base = (x: 32767, y: 32767)
    var info: [String: JSONValue] = [:]
    /// Cómo guarda cada tipo de mapa una habitación y una pared.
    var encoding: (Character) -> UInt8 = { $0 == "#" ? 0x80 : UInt8(String($0)) ?? 0 }

    /// Las casillas miden 50 mm y la de abajo a la izquierda está en (-100, 200).
    var text: String {
        get throws {
            let header = [identifier, 1, robot.x, robot.y, 0, base.x, base.y, 0, 50, rows[0].count, rows.count, -100, 200]
            var data = Data()
            for (index, number) in header.enumerated() {
                withUnsafeBytes(of: Int16(number).littleEndian) { data.append(contentsOf: $0) }
                if index == 1 { data.append(UInt8(ascii: "I")) }
            }
            // En el fichero, la primera fila es la de abajo.
            data.append(contentsOf: rows.reversed().joined().map(encoding))
            data.append(Data(JSONValue.object(info).json.utf8))
            let packed = Data([0x78, 0x9C]) + Data(referencing: try NSData(data: data).compressed(using: .zlib)) + Data(count: 4)
            return packed.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
        }
    }

    /// Como llega al preguntarle al robot: el mapa guardado va dentro del que está haciendo.
    func live(_ info: [String: JSONValue] = [:]) throws -> String {
        var outside = MapFile(rows: ["..", ".."], robot: robot, base: base)
        outside.info = info.merging(["rism": .text(try text), "ris": .number(2)]) { field, _ in field }
        return try outside.text
    }
}

private extension VacuumMap {
    /// Para compararlo de un vistazo.
    var drawing: [String] {
        (0..<height).map { y in
            (0..<width).map { x in
                switch self[x, y] {
                case Self.outside: "."
                case Self.wall: "#"
                case Self.floor: "-"
                case let room: "\(room)"
                }
            }.joined()
        }
    }
}

struct VacuumMapTests {
    private func base64(_ name: String) -> JSONValue { .text(Data(name.utf8).base64EncodedString()) }

    @Test func itIsCroppedAndHasItsRooms() throws {
        let map = try VacuumMapDecoder.map(from: MapFile().text)
        #expect(map.drawing == ["########", "#11#222#", "#11#222#", "#11#222#", "#222222#", "#222222#", "########"])
        #expect(map.rooms.map(\.id) == [1, 2])
        #expect(map.rooms.map(\.name) == ["Habitación 1", "Habitación 2"])
        // Seis casillas de 5 × 5 cm.
        #expect(abs(map.rooms[0].area - 0.015) < 0.0001)
        #expect(map.base == nil)
        #expect(map.robot == nil)
        #expect(map.path.isEmpty)
        // El nombre va dentro de la habitación.
        for room in map.rooms { #expect(Int(map[Int(room.center.x), Int(room.center.y)]) == room.id) }
    }

    @Test(arguments: [
        (90, ["#######", "#22222#", "#22222#", "#22222#", "####22#", "#11122#", "#11122#", "#######"]),
        (180, ["########", "#222222#", "#222222#", "#222#11#", "#222#11#", "#222#11#", "########"]),
        (270, ["#######", "#22111#", "#22111#", "#22####", "#22222#", "#22222#", "#22222#", "#######"])
    ])
    func itIsTurnedLikeInDreamehome(rotation: Int, drawing: [String]) throws {
        // La base está en el centro de la casilla de arriba a la izquierda de la habitación 1.
        let file = MapFile(base: (x: -100 + 2 * 50 + 25, y: 200 + 6 * 50 + 25))
        let map = try VacuumMapDecoder.map(from: file.live(["mra": .number(Double(rotation))]))
        #expect(map.drawing == drawing)
        let base = try #require(map.base)
        #expect(map.room(at: base)?.id == 1)
        // Sigue en la esquina de la habitación: tiene pared a dos lados.
        let (x, y) = (Int(base.x), Int(base.y))
        #expect([map[x - 1, y], map[x + 1, y], map[x, y - 1], map[x, y + 1]].count { $0 == VacuumMap.wall } == 2)
    }

    @Test func roomsAreCalledLikeInDreamehome() throws {
        var file = MapFile(rows: ["11223344", "11223344", "11223344", "55667788", "55667788"])
        file.info["seg_inf"] = .object([
            "1": .object(["type": .number(6), "index": .number(0)]),
            "2": .object(["type": .number(6), "index": .number(1)]),
            "3": .object(["type": .number(0), "name": base64("Cuarto de Ana")]),
            "4": .object(["type": .number(4), "name": base64("COMEDOR")]),
            "5": .object(["type": .number(0), "name": base64("TV")]),
            "6": .object(["type": .number(99)]),
            "7": .object(["type": .number(8), "name": base64(" ")])
        ])
        let names = try VacuumMapDecoder.map(from: file.text).rooms.map(\.name)
        #expect(names == [
            "Baño", "Baño 2", "Cuarto de Ana", "Comedor", "TV", "Habitación 6", "Pasillo", "Habitación 8"
        ])
    }

    @Test func neighborsDoNotShareTheirColor() throws {
        var file = MapFile(rows: ["11223344", "11223344", "11223344", "55667788", "55667788"])
        let neighbors = [1: [2, 5], 2: [1, 3, 5, 6], 3: [2, 4, 6, 7], 4: [3, 7, 8], 5: [1, 2, 6], 6: [2, 3, 5, 7], 7: [3, 4, 6, 8], 8: [4, 7]]
        file.info["seg_inf"] = .object(Dictionary(uniqueKeysWithValues: neighbors.map { id, others in
            ("\(id)", .object(["nei_id": .list(others.map { .number(Double($0)) })]))
        }))
        let rooms = try VacuumMapDecoder.map(from: file.text).rooms
        for room in rooms {
            for other in rooms where neighbors[room.id]?.contains(other.id) == true { #expect(room.color != other.color) }
        }
        #expect(Set(rooms.map(\.color)) == [0, 1, 2, 3])
    }

    @Test func itKnowsWhereTheRobotHasBeen() throws {
        let file = MapFile(robot: (x: 75, y: 375), base: (x: -25, y: 575))
        let map = try VacuumMapDecoder.map(from: file.live([
            "tr": .text("S-25,575L0,-100L50,0W25,475L50,-100l75,375M0,0"), "sa": .list([.list([.number(2), .number(1)])]),
            "cleanset": .object(["1": .list([3, 2, 2, 1].map(JSONValue.number)), "2": .list([1, 4, 0].map(JSONValue.number))])
        ]))
        func at(_ x: Double, _ y: Double) -> VacuumMap.Position { VacuumMap.Position(x: x, y: y) }
        #expect(map.base == at(0.5, 0.5))
        #expect(map.robot == at(2.5, 4.5))
        // Un tramo con una sola posición no pinta nada.
        #expect(map.path == [
            [at(0.5, 0.5), at(0.5, 2.5), at(1.5, 2.5)], [at(1.5, 2.5), at(2.5, 4.5), at(2.5, 4.5)]
        ])
        #expect(map.activeRooms == [2])
        // El agua del mapa cuenta desde 2 y la de las órdenes, desde 1.
        #expect(map.rooms[0].settings == VacuumMap.RoomSettings(suction: 3, water: 1, times: 2))
        #expect(map.rooms[1].settings == VacuumMap.RoomSettings(suction: 1, water: 3, times: 1))
    }

    /// Si el mapa del momento no trae las habitaciones, están en el de la lista de guardados.
    @Test func theSavedMapCanComeApart() throws {
        var live = MapFile(rows: ["..", ".."], base: (x: -25, y: 575))
        live.info = ["ris": .number(2)]
        #expect(throws: VacuumMapDecoder.Failure.empty) { try VacuumMapDecoder.map(from: live.text) }
        let saved = VacuumMapDecoder.SavedMap(text: try MapFile(identifier: 7).text, rotation: 180)
        #expect(VacuumMapDecoder.identifier(of: saved.text) == 7)
        let map = try VacuumMapDecoder.map(from: live.text, saved: saved)
        #expect(map.rooms.count == 2)
        #expect(map.drawing.first == "########")
        #expect(map.drawing[1] == "#222222#", "Girado como en Dreamehome")
        #expect(map.base != nil)
    }

    @Test func hiddenRoomsCannotBeChosen() throws {
        let map = try VacuumMapDecoder.map(from: MapFile().live(["delsr": .list([.number(1)])]))
        #expect(map.rooms.map(\.id) == [2])
        #expect(map[1, 1] == VacuumMap.floor)
    }

    @Test func otherKindsOfMapsAreUnderstood() throws {
        // Mientras hace el primero no hay habitaciones: solo suelo y pared.
        var first = MapFile(rows: ["#####", "#111#", "#131#", "#111#", "#####"])
        first.info["ris"] = .number(0)
        first.encoding = { $0 == "#" ? 2 : UInt8(String($0)) ?? 0 }
        let floor = try VacuumMapDecoder.map(from: first.text)
        #expect(floor.drawing == ["#####", "#---#", "#---#", "#---#", "#####"])
        #expect(floor.rooms.isEmpty)

        // Con las habitaciones en la parte alta del byte.
        var framed = MapFile()
        framed.info["fsm"] = .number(1)
        framed.encoding = { $0 == "#" ? 63 << 2 : (UInt8(String($0)) ?? 0) << 2 }
        #expect(try VacuumMapDecoder.map(from: framed.text).drawing == VacuumMapDecoder.map(from: MapFile().text).drawing)

        // Y el de los robots más nuevos.
        var newer = MapFile()
        newer.info["saveMapId"] = .number(7)
        newer.encoding = { $0 == "#" ? 0x3F : UInt8(String($0)) ?? 0 }
        #expect(try VacuumMapDecoder.map(from: newer.text).drawing == VacuumMapDecoder.map(from: MapFile().text).drawing)
    }

    /// El mismo mapa de los demás tests, cifrado aparte con `openssl`. Detrás de la coma va su clave.
    private static let encrypted = """
        NN2tf0FP_AuWAOeaAHRMJoQVdU_DPxk_OeEY7m6oeJLBVlDYBumADlTh7vOfrLlmY7JjoCXJkbDnmWX-e3P3Iw,q7bX2\
        
        """

    @Test func encryptedMapsAreOpenedWithTheirKey() throws {
        #expect(try VacuumMapDecoder.map(from: Self.encrypted) == VacuumMapDecoder.map(from: MapFile().text))
        #expect(throws: VacuumMapDecoder.Failure.encrypted) { try VacuumMapDecoder.map(from: Self.encrypted + "x") }
    }

    @Test func whatIsNotAMapSaysSo() throws {
        #expect(throws: VacuumMapDecoder.Failure.damaged) { try VacuumMapDecoder.map(from: "") }
        #expect(throws: VacuumMapDecoder.Failure.damaged) { try VacuumMapDecoder.map(from: "no es un mapa") }
        #expect(throws: VacuumMapDecoder.Failure.damaged) { try VacuumMapDecoder.map(from: String(MapFile().text.prefix(40))) }
        #expect(throws: VacuumMapDecoder.Failure.encrypted) { try VacuumMapDecoder.map(from: MapFile().text + ",clave") }
        #expect(throws: VacuumMapDecoder.Failure.empty) { try VacuumMapDecoder.map(from: MapFile(rows: ["..", ".."]).text) }
    }

    @Test func aFingerBetweenFurnitureStillFindsTheRoom() throws {
        let map = try VacuumMapDecoder.map(from: MapFile().text)
        #expect(map.room(at: VacuumMap.Position(x: 1.5, y: 1.5))?.id == 1)
        // Encima de la pared, la habitación de al lado.
        #expect(map.room(at: VacuumMap.Position(x: 0.2, y: 2.5))?.id == 1)
        #expect(map.room(at: VacuumMap.Position(x: 40, y: 40)) == nil)
        #expect(map.room(at: VacuumMap.Position(x: .nan, y: 1)) == nil)
    }

    @Test func theDemoHouseIsComplete() throws {
        let map = try VacuumMapDecoder.map(from: DemoData.vacuumMap)
        #expect(map.rooms.map(\.name) == [
            "Salón", "Cocina", "Baño", "Pasillo", "Dormitorio", "Despacho", "Balcón"
        ])
        #expect(map.activeRooms == [2])
        let robot = try #require(map.robot)
        #expect(map.room(at: robot)?.name == "Cocina")
        #expect(map.path.count == 1)
    }
}
