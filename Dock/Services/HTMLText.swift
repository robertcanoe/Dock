import Foundation

/// Convierte HTML en líneas de texto. No pretende ser un navegador: basta para leer artículos con
/// encabezados, párrafos y listas.
enum HTMLText {
    struct Line: Equatable, Sendable {
        let text: String
        /// Verdadero si viene de un elemento de lista (`<li>`).
        let isListItem: Bool
    }

    private static let bullet = "\u{2022}"

    static func lines(in html: String) -> [Line] {
        var text = articleBody(of: html)
        for pattern in [#"<!--.*?-->"#, #"<(script|style|svg|nav|footer)\b.*?</\1\s*>"#] {
            text = replacing(pattern, in: text, with: " ")
        }
        // Los saltos de línea del código fuente no significan nada; los que cuentan son los de bloque.
        text = replacing(#"\s+"#, in: text, with: " ")
        text = replacing(#"<li\b[^>]*>"#, in: text, with: "\n\(bullet)")
        text = replacing(#"</?(p|div|h[1-6]|ul|ol|li|tr|table|section|article|blockquote|br|hr)\b[^>]*>"#, in: text, with: "\n")
        text = replacing(#"<[^>]+>"#, in: text, with: "")
        text = decodingEntities(in: text)

        // Un <li> con párrafos dentro deja la viñeta sola: la hereda la línea siguiente.
        var lines: [Line] = []
        var pendingBullet = false
        for raw in text.split(separator: "\n") {
            let hasBullet = raw.contains(bullet)
            let content = raw.replacingOccurrences(of: bullet, with: "")
                .replacingOccurrences(of: "\u{00A0}", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if content.isEmpty {
                pendingBullet = pendingBullet || hasBullet
            } else {
                lines.append(Line(text: content, isListItem: hasBullet || pendingBullet))
                pendingBullet = false
            }
        }
        return lines
    }

    /// Cuerpo del artículo en la plantilla de Zendesk que usa COROS; si no aparece, todo el documento.
    private static func articleBody(of html: String) -> String {
        guard let start = html.range(of: #"class="[^"]*article-?_?_?body[^"]*""#, options: .regularExpression) else { return html }
        let body = html[start.upperBound...]
        let end = body.range(
            of: #"</article>|<[^<>]*class="[^"]*article-(votes|footer|relatives|comments)[^"]*""#,
            options: .regularExpression
        )
        return "<div " + body[..<(end?.lowerBound ?? body.endIndex)]
    }

    private static func replacing(_ pattern: String, in text: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return text
        }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template)
    }

    private static let entities = [
        "nbsp": " ", "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "ndash": "–", "mdash": "—",
        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "hellip": "…", "bull": "•", "middot": "·",
        "deg": "°", "trade": "™", "reg": "®", "copy": "©"
    ]

    private static func decodingEntities(in text: String) -> String {
        text.replacing(/&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);/) { match -> String in
            let name = match.output.1
            if name.hasPrefix("#") {
                let code = name.hasPrefix("#x") ? UInt32(name.dropFirst(2), radix: 16) : UInt32(name.dropFirst())
                return code.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? ""
            }
            return entities[String(name)] ?? String(match.output.0)
        }
    }
}
