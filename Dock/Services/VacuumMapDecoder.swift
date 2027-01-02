import Compression
import Foundation

/// Lee los mapas de los robots de Dreame.
///
/// Cada uno es un fichero en base 64 y comprimido: una cabecera de 27 bytes, una imagen con un byte por casilla y, al
/// final, un JSON con lo demás. Dentro del JSON viene a su vez otro mapa, `rism`, con las habitaciones guardadas. El
/// formato no está documentado: los números salen de dreame-vacuum (https://github.com/Tasshack/dreame-vacuum).
enum VacuumMapDecoder {
    enum Failure: Error, Equatable {
        /// Está cifrado de una manera que Dock no conoce.
        case encrypted
        case damaged
        /// Todavía no ha hecho ninguno.
        case empty
    }

    /// Mapa de la lista de los guardados, que va en un fichero aparte.
    struct SavedMap: Sendable {
        let text: String
        /// Grados que lo ha girado el usuario en Dreamehome.
        var rotation: Int?
    }

    /// - Parameter saved: el mapa guardado, por si este no lo trae dentro.
    static func map(from text: String, saved: SavedMap? = nil) throws -> VacuumMap {
        let live = try Frame(text)
        // El mapa guardado tiene toda la casa; el de fuera, solo lo que ve en la limpieza en marcha.
        let inner = (live.info["rism"]?.text ?? saved?.text).flatMap { try? Frame($0, isSaved: true) }
        return try map(of: inner ?? live, live: live, rotation: live.info["mra"]?.integer ?? saved?.rotation)
    }

    /// Número de un mapa, con el que la lista de los guardados dice cuál está en uso.
    static func identifier(of text: String) -> Int? { (try? Frame(text, isSaved: true))?.identifier }

    private static func map(of frame: Frame, live: Frame, rotation: Int?) throws -> VacuumMap {
        let hidden = Set((live.info["delsr"] ?? frame.info["delsr"])?.list?.compactMap(\.integer) ?? [])
        let cells = frame.cells.map { cell in hidden.contains(Int(cell)) ? VacuumMap.floor : cell }
        guard let grid = Grid(cells, of: frame, rotation: rotation ?? frame.info["mra"]?.integer ?? 0) else {
            throw Failure.empty
        }
        return VacuumMap(
            width: grid.width, height: grid.height, cells: grid.cells,
            rooms: rooms(in: grid, described: frame.info["seg_inf"], settings: live.info["cleanset"]),
            base: live.base.map(grid.position), robot: live.robot.map(grid.position),
            path: path(live.info["tr"]?.text ?? "").map { $0.map(grid.position) },
            activeRooms: Set(live.info["sa"]?.list?.compactMap { $0.list?.first?.integer } ?? [])
        )
    }

    // MARK: - Habitaciones

    private static func rooms(in grid: Grid, described: JSONValue?, settings: JSONValue?) -> [VacuumMap.Room] {
        let spaces = grid.spaces()
        let colors = colors(of: spaces.keys.sorted(), neighbors: described)
        return spaces.sorted { $0.key < $1.key }.map { id, space in
            let info = described?["\(id)"]
            var room = VacuumMap.Room(id: id, center: space.center, width: space.width, area: space.area)
            room.customName = info?["name"]?.text.flatMap { Data(base64Encoded: $0) }
                .flatMap { String(data: $0, encoding: .utf8) }
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : $0 }
            room.kind = info?["type"]?.integer.flatMap(RoomKind.init)
            room.index = info?["index"]?.integer ?? 0
            room.color = colors[id] ?? 0
            room.settings = settings?["\(id)"]?.list.flatMap(Self.settings)
            return room
        }
    }

    /// Potencia, agua y pasadas. El agua cuenta aquí desde 2, y en las órdenes, desde 1.
    private static func settings(_ values: [JSONValue]) -> VacuumMap.RoomSettings? {
        let values = values.map(\.integer)
        guard values.count > 2, let suction = values[0], let water = values[1], let times = values[2] else { return nil }
        return VacuumMap.RoomSettings(suction: suction, water: (2...4).contains(water) ? water - 1 : 1, times: max(1, times))
    }

    /// Reparte cuatro colores como Dreamehome: empieza por las que tocan a más habitaciones y da a cada una el que
    /// menos se ha usado de los que no tienen sus vecinas.
    private static func colors(of ids: [Int], neighbors described: JSONValue?) -> [Int: Int] {
        let neighbors = ids.reduce(into: [Int: [Int]]()) {
            $0[$1] = described?["\($1)"]?["nei_id"]?.list?.compactMap(\.integer) ?? []
        }
        var colors: [Int: Int] = [:]
        for id in ids.sorted(by: { (-neighbors[$0, default: []].count, $0) < (-neighbors[$1, default: []].count, $1) }) {
            let taken = Set(neighbors[id, default: []].compactMap { colors[$0] })
            let uses = (0..<4).map { color in (color: color, count: colors.values.count { $0 == color }) }
            colors[id] = uses.filter { !taken.contains($0.color) }.min { ($0.count, $0.color) < ($1.count, $1.color) }?.color ?? 0
        }
        return colors
    }

    // MARK: - Recorrido

    /// «S10,20L5,0L0,-5»: la S empieza un tramo en un punto y cada L avanza desde el anterior. Las demás letras son
    /// también principios de tramo, según vaya barriendo o fregando, menos la l, que sigue el anterior hasta un punto.
    static func path(_ text: String) -> [[(x: Double, y: Double)]] {
        var path: [[(x: Double, y: Double)]] = []
        var current = (x: 0.0, y: 0.0)
        for step in text.matches(of: /([MWSLl])(-?\d+),(-?\d+)/) {
            guard let x = Double(step.output.2), let y = Double(step.output.3) else { continue }
            let isRelative = step.output.1 == "L"
            current = isRelative ? (current.x + x, current.y + y) : (x, y)
            if path.isEmpty || !isRelative && step.output.1 != "l" { path.append([]) }
            path[path.count - 1].append(current)
        }
        return path.filter { $0.count > 1 }
    }
}

// MARK: - Fichero

/// Un mapa tal como llega, con las posiciones en milímetros.
private struct Frame {
    private static let headerSize = 27

    let identifier: Int
    let width: Int
    let height: Int
    /// Milímetros que mide una casilla.
    let cellSize: Int
    /// Posición de la primera casilla.
    let left: Int
    let bottom: Int
    let robot: (x: Double, y: Double)?
    let base: (x: Double, y: Double)?
    let info: JSONValue
    /// Por filas, de abajo arriba, con los valores de `VacuumMap`.
    let cells: [UInt8]

    init(_ text: String, isSaved: Bool = false) throws {
        // Detrás de una coma viene la clave de los que van cifrados.
        let parts = text.split(separator: ",", maxSplits: 1)
        let base64 = (parts.first ?? "").replacing("-", with: "+").replacing("_", with: "/").filter { !$0.isWhitespace && $0 != "=" }
        let padding = String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let packed = Data(base64Encoded: base64 + padding) else { throw VacuumMapDecoder.Failure.damaged }
        let candidates = parts.count > 1 ? VacuumMapCipher.openings(of: packed, key: String(parts[1])) : [packed]
        guard let data = candidates.lazy.compactMap(Self.unpacked).first(where: { $0.count > Self.headerSize }) else {
            throw parts.count > 1 ? VacuumMapDecoder.Failure.encrypted : .damaged
        }

        let bytes = [UInt8](data)
        func number(at index: Int) -> Int { Int(Int16(bitPattern: UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8)) }
        identifier = number(at: 0)
        (cellSize, width, height) = (number(at: 17), number(at: 19), number(at: 21))
        (left, bottom) = (number(at: 23), number(at: 25))
        guard cellSize > 0, width > 0, height > 0, bytes.count >= Self.headerSize + width * height else {
            throw VacuumMapDecoder.Failure.damaged
        }
        let pixels = bytes[Self.headerSize..<Self.headerSize + width * height]
        info = (try? JSONDecoder().decode(JSONValue.self, from: data.dropFirst(Self.headerSize + pixels.count))) ?? .null

        // 32767 es que no lo sabe.
        func position(at index: Int, isMissing: Bool?) -> (x: Double, y: Double)? {
            let (x, y, angle) = (number(at: index), number(at: index + 2), number(at: index + 4))
            let isUnknown = isMissing == true || angle == 32767 || x == 32767 && y == 32767
            return isUnknown ? nil : (Double(x), Double(y))
        }
        robot = position(at: 5, isMissing: info["nr"]?.bool)
        base = position(at: 11, isMissing: info["nc"]?.bool)
        cells = pixels.map(Self.reading(info, isSaved: isSaved))
    }

    /// Cada tipo de mapa guarda las casillas a su manera.
    private static func reading(_ info: JSONValue, isSaved: Bool) -> (UInt8) -> UInt8 {
        /// Sin habitaciones: 1 y 3 son suelo, y 2, pared.
        func plain(_ value: UInt8) -> UInt8 {
            switch value {
            case 1, 3: VacuumMap.floor
            case 2: VacuumMap.wall
            default: VacuumMap.outside
            }
        }
        if !isSaved, info["fsm"]?.integer == 1 {
            return { pixel in
                switch pixel >> 2 {
                case 0: plain(pixel & 0b11)
                case 61, 62: VacuumMap.floor
                case 63: VacuumMap.wall
                case let room: room
                }
            }
        }
        if !isSaved, let status = info["ris"]?.integer, status >= 0 { return { plain($0 & 0b11) } }
        // El de los robots más nuevos: cinco bits para la habitación y dos para la pared.
        if info["saveMapId"] != nil || info["curtain"] != nil {
            return { pixel in
                switch (pixel & 0x1F, pixel >> 5 & 0b11) {
                case (0, _): VacuumMap.outside
                case (31, 0): VacuumMap.floor
                case (let room, 0): room
                default: VacuumMap.wall
                }
            }
        }
        return { $0 >> 7 == 1 ? VacuumMap.wall : $0 & 0x3F }
    }

    /// Descomprime zlib, o devuelve `nil` si no lo es. Detrás puede venir el relleno del cifrado.
    private static func unpacked(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 6, bytes[0] & 0x0F == 8, (Int(bytes[0]) << 8 | Int(bytes[1])) % 31 == 0 else { return nil }
        // No dice cuánto ocupa abierto: si no cabe, se repite con más sitio.
        var capacity = max(1 << 16, bytes.count * 16)
        while capacity <= 1 << 26 {
            var output = [UInt8](repeating: 0, count: capacity)
            let count = bytes[2...].withUnsafeBufferPointer { input -> Int in
                guard let start = input.baseAddress else { return 0 }
                return compression_decode_buffer(&output, capacity, start, input.count, nil, COMPRESSION_ZLIB)
            }
            if count < capacity { return count > 0 ? Data(output[..<count]) : nil }
            capacity *= 4
        }
        return nil
    }
}

// MARK: - Casillas

/// Las casillas ya recortadas y giradas como se enseñan.
private struct Grid {
    private(set) var width: Int
    private(set) var height: Int
    private(set) var cells: [UInt8]

    private let frame: Frame
    /// Lo que se ha recortado por cada lado.
    private let cropLeft: Int
    private let cropTop: Int
    private let croppedWidth: Int
    private let croppedHeight: Int
    private let rotation: Int

    /// `nil` si no hay nada.
    init?(_ source: [UInt8], of frame: Frame, rotation: Int) {
        var (minX, maxX, minY, maxY) = (Int.max, -1, Int.max, -1)
        for y in 0..<frame.height {
            for x in 0..<frame.width where source[y * frame.width + x] != VacuumMap.outside {
                (minX, maxX, minY, maxY) = (min(minX, x), max(maxX, x), min(minY, y), max(maxY, y))
            }
        }
        // Un punto suelto es un mapa vacío.
        guard maxX - minX > 2, maxY - minY > 2 else { return nil }

        self.frame = frame
        self.rotation = (rotation % 360 + 360) % 360
        // En el fichero la primera fila es la de abajo.
        (cropLeft, cropTop) = (minX, frame.height - 1 - maxY)
        (croppedWidth, croppedHeight) = (maxX - minX + 1, maxY - minY + 1)
        let isSideways = self.rotation == 90 || self.rotation == 270
        (width, height) = isSideways ? (croppedHeight, croppedWidth) : (croppedWidth, croppedHeight)
        cells = Array(repeating: VacuumMap.outside, count: width * height)
        for y in 0..<croppedHeight {
            for x in 0..<croppedWidth {
                let place = rotated(Double(x) + 0.5, Double(y) + 0.5)
                cells[Int(place.y) * width + Int(place.x)] = source[(maxY - y) * frame.width + minX + x]
            }
        }
    }

    /// Pasa de milímetros a casillas.
    func position(_ point: (x: Double, y: Double)) -> VacuumMap.Position {
        let x = (point.x - Double(frame.left)) / Double(frame.cellSize)
        let y = Double(frame.height) - (point.y - Double(frame.bottom)) / Double(frame.cellSize)
        return rotated(x - Double(cropLeft), y - Double(cropTop))
    }

    /// Gira hacia la izquierda, como Dreamehome.
    private func rotated(_ x: Double, _ y: Double) -> VacuumMap.Position {
        switch rotation {
        case 90: VacuumMap.Position(x: y, y: Double(croppedWidth) - x)
        case 180: VacuumMap.Position(x: Double(croppedWidth) - x, y: Double(croppedHeight) - y)
        case 270: VacuumMap.Position(x: Double(croppedHeight) - y, y: x)
        default: VacuumMap.Position(x: x, y: y)
        }
    }

    /// Sitio que ocupa cada habitación.
    func spaces() -> [Int: (center: VacuumMap.Position, width: Double, area: Double)] {
        func isSameRoom(_ index: Int, _ x: Int, _ y: Int) -> Bool {
            (0..<width).contains(x) && (0..<height).contains(y) && cells[y * width + x] == cells[index]
        }
        // Cuántas casillas hay hasta el borde de la habitación: una pasada desde cada esquina.
        var depth = Array(repeating: 0, count: cells.count)
        for index in cells.indices {
            let (x, y) = (index % width, index / width)
            depth[index] = 1 + min(isSameRoom(index, x - 1, y) ? depth[index - 1] : 0, isSameRoom(index, x, y - 1) ? depth[index - width] : 0)
        }
        for index in cells.indices.reversed() {
            let (x, y) = (index % width, index / width)
            let after = 1 + min(isSameRoom(index, x + 1, y) ? depth[index + 1] : 0, isSameRoom(index, x, y + 1) ? depth[index + width] : 0)
            depth[index] = min(depth[index], after)
        }

        var totals: [Int: (x: Double, y: Double, count: Double, columns: ClosedRange<Int>)] = [:]
        for (index, cell) in cells.enumerated() where (1...63).contains(cell) {
            let (x, y) = (index % width, index / width)
            let total = totals[Int(cell), default: (0, 0, 0, x...x)]
            let columns = min(total.columns.lowerBound, x)...max(total.columns.upperBound, x)
            totals[Int(cell)] = (total.x + Double(x), total.y + Double(y), total.count + 1, columns)
        }
        var best: [Int: (score: Double, index: Int)] = [:]
        for (index, cell) in cells.enumerated() {
            guard let total = totals[Int(cell)] else { continue }
            // A igual distancia de las paredes, gana el más centrado.
            let distance = hypot(Double(index % width) - total.x / total.count, Double(index / width) - total.y / total.count)
            let score = Double(depth[index]) - distance * 0.15
            if score > best[Int(cell)]?.score ?? -.infinity { best[Int(cell)] = (score, index) }
        }
        let cellArea = pow(Double(frame.cellSize) / 1000, 2)
        return totals.reduce(into: [:]) { spaces, total in
            guard let index = best[total.key]?.index else { return }
            let center = VacuumMap.Position(x: Double(index % width) + 0.5, y: Double(index / width) + 0.5)
            spaces[total.key] = (center, Double(total.value.columns.count), total.value.count * cellArea)
        }
    }
}
