import Foundation

/// Respuesta con la que la antena, el router o la nube de Starlink dicen que no.
struct GRPCError: Error, Equatable {
    /// 5: no existe o no está conectado. 7: no permitido. 16: falta entrar en la cuenta.
    let code: Int
    let message: String
}

/// Las preguntas y las respuestas de Starlink viajan por HTTP dentro de este envoltorio (gRPC-Web): una marca,
/// el tamaño y el mensaje.
enum GRPCWeb {
    private static let headerSize = 5
    /// Marca del último trozo, que no lleva un mensaje, sino cómo ha ido.
    private static let trailerFlag: UInt8 = 0x80

    static func request(_ message: [UInt8], to url: URL) -> HTTPRequest {
        let size = withUnsafeBytes(of: UInt32(message.count).bigEndian, Array.init)
        return HTTPRequest(
            url: url, method: "POST",
            headers: ["Content-Type": "application/grpc-web+proto", "X-Grpc-Web": "1"],
            body: Data([0] + size + message)
        )
    }

    /// Mensaje que hay en una respuesta correcta.
    static func message(in response: HTTPResponse) throws -> ProtobufMessage {
        // Si no hay nada que contar, el resultado va en las cabeceras.
        try check(response.headers)
        guard 200..<300 ~= response.status else { throw ServiceError.http(response.status) }

        var message: ArraySlice<UInt8>?
        var rest = Array(response.data)[...]
        while rest.count >= headerSize {
            let flag = rest[rest.startIndex]
            let size = rest.dropFirst().prefix(headerSize - 1).reduce(0) { $0 << 8 | Int($1) }
            let content = rest.dropFirst(headerSize).prefix(size)
            guard content.count == size else { throw ServiceError.unexpectedFormat }
            if flag & trailerFlag == 0 { message = content } else { try check(headers(in: content)) }
            rest = rest.dropFirst(headerSize + size)
        }
        guard let message, let answer = try? ProtobufMessage(message) else { throw ServiceError.unexpectedFormat }
        return answer
    }

    private static func check(_ headers: [String: String]) throws {
        guard let code = headers["grpc-status"].flatMap(Int.init), code != 0 else { return }
        let message = headers["grpc-message"] ?? ""
        throw GRPCError(code: code, message: message.removingPercentEncoding ?? message)
    }

    private static func headers(in content: ArraySlice<UInt8>) -> [String: String] {
        let lines = String(decoding: content, as: UTF8.self).split(whereSeparator: \.isNewline)
        return Dictionary(lines.compactMap { line in
            guard let colon = line.firstIndex(of: ":") else { return nil }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            return (line[..<colon].lowercased(), value)
        }) { first, _ in first }
    }
}
