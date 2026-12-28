import Foundation

/// Mensaje en el formato con el que habla la antena de Starlink (Protocol Buffers): campos con número y sin nombre.
///
/// Los que valen cero, «no» o texto vacío no se mandan, así que un campo que falta no es un error.
struct ProtobufMessage: Hashable, Sendable {
    struct Malformed: Error {}

    private enum Value: Hashable, Sendable {
        /// Enteros, síes y noes, y opciones de una lista.
        case number(UInt64)
        /// Decimales de 32 y de 64 bits, tal como llegan.
        case bits32(UInt32)
        case bits64(UInt64)
        /// Textos, otros mensajes y listas de decimales.
        case bytes(ArraySlice<UInt8>)
    }

    private var fields: [Int: [Value]] = [:]

    init(_ bytes: some Sequence<UInt8>) throws {
        var reader = Reader(rest: Array(bytes)[...])
        while !reader.rest.isEmpty {
            let key = try reader.varint()
            let value: Value = switch key & 7 {
            case 0: .number(try reader.varint())
            case 1: .bits64(try reader.integer())
            case 2: .bytes(try reader.bytes(try reader.varint()))
            case 5: .bits32(try reader.integer())
            default: throw Malformed()
            }
            fields[Int(truncatingIfNeeded: key >> 3), default: []].append(value)
        }
    }

    // MARK: - Lectura

    func integer(_ number: Int) -> Int? {
        guard case .number(let value) = fields[number]?.last else { return nil }
        return Int(truncatingIfNeeded: value)
    }

    func flag(_ number: Int) -> Bool { (integer(number) ?? 0) != 0 }

    /// `nil` si falta o si no es un número: la antena manda «NaN» cuando no lo sabe.
    func decimal(_ number: Int) -> Double? {
        let value: Double? = switch fields[number]?.last {
        case .bits32(let bits): Double(Float(bitPattern: bits))
        case .bits64(let bits): Double(bitPattern: bits)
        default: nil
        }
        return value?.isFinite == true ? value : nil
    }

    /// Lista de decimales, que suelen ir todos juntos en un solo campo.
    func decimals(_ number: Int) -> [Float] {
        (fields[number] ?? []).flatMap { value -> [Float] in
            switch value {
            case .bits32(let bits):
                return [Float(bitPattern: bits)]
            case .bytes(let bytes):
                var reader = Reader(rest: bytes)
                return (0..<bytes.count / 4).compactMap { _ in try? Float(bitPattern: reader.integer()) }
            default:
                return []
            }
        }
    }

    func text(_ number: Int) -> String? { texts(number).last }

    func texts(_ number: Int) -> [String] { contents(number).map { String(decoding: $0, as: UTF8.self) } }

    /// Otro mensaje que va dentro de este.
    func message(_ number: Int) -> ProtobufMessage? { messages(number).last }

    func messages(_ number: Int) -> [ProtobufMessage] { contents(number).compactMap { try? ProtobufMessage($0) } }

    private func contents(_ number: Int) -> [ArraySlice<UInt8>] {
        (fields[number] ?? []).compactMap { value in
            if case .bytes(let bytes) = value { bytes } else { nil }
        }
    }

    // MARK: - Escritura

    /// Campo con un texto o con otro mensaje dentro, listo para mandar.
    static func field(_ number: Int, _ content: some Collection<UInt8>) -> [UInt8] {
        varint(UInt64(number << 3 | 2)) + varint(UInt64(content.count)) + content
    }

    /// Entero de tamaño variable: siete bits en cada byte y uno que dice si hay más.
    static func varint(_ value: UInt64) -> [UInt8] {
        value < 0x80 ? [UInt8(value)] : [UInt8(value & 0x7F) | 0x80] + varint(value >> 7)
    }
}

private struct Reader {
    var rest: ArraySlice<UInt8>

    mutating func varint() throws -> UInt64 {
        var value: UInt64 = 0
        for shift in stride(from: 0, to: 64, by: 7) {
            guard let byte = rest.popFirst() else { break }
            value |= UInt64(byte & 0x7F) << UInt64(shift)
            if byte & 0x80 == 0 { return value }
        }
        throw ProtobufMessage.Malformed()
    }

    mutating func bytes(_ count: UInt64) throws -> ArraySlice<UInt8> {
        guard count <= UInt64(rest.count) else { throw ProtobufMessage.Malformed() }
        defer { rest = rest.dropFirst(Int(count)) }
        return rest.prefix(Int(count))
    }

    /// Número de tamaño fijo, con el byte menos importante delante.
    mutating func integer<Number: FixedWidthInteger>() throws -> Number {
        try bytes(UInt64(Number.bitWidth / 8)).reversed().reduce(0) { $0 << 8 | Number($1) }
    }
}
