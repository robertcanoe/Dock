import Foundation

/// Versión de firmware publicada en un artículo de *Release Notes* de COROS.
struct CorosRelease: Equatable, Sendable {
    let version: String
    let date: Date?
    /// Cambios destacados, uno por elemento.
    let highlights: [String]
}

/// Extrae la última versión de firmware del HTML de un artículo de *Release Notes*.
///
/// Los artículos listan una entrada por versión: un encabezado con la fecha y la versión
/// («November 25, 2026 - V3.2208.0», aunque el orden y el formato varían) y debajo los cambios.
/// También mencionan versiones de la app de COROS, que no deben confundirse con el firmware; por
/// eso solo cuentan las que están en un encabezado y no en mitad de una frase.
enum CorosReleaseNotesParser {
    static let maxHighlights = 6

    static func latestRelease(in html: String) -> CorosRelease? {
        let lines = HTMLText.lines(in: html)
        var headings = lines.indices.compactMap { heading(at: $0, in: lines, isListItem: false) }
        // Si no hay encabezados sueltos, puede que la página los haya puesto como lista.
        if headings.isEmpty { headings = lines.indices.compactMap { heading(at: $0, in: lines, isListItem: true) } }

        // Las betas solo se ofrecen a quien participa en ellas: no son una actualización pendiente.
        let published = headings.filter { !$0.isBeta }
        guard let newest = published.map(\.version).max() else { return nil }

        let releases = published.filter { $0.version == newest }.map { heading in
            let start = heading.lastLine + 1
            let end = headings.first { $0.line > heading.line }?.line ?? lines.endIndex
            return CorosRelease(
                version: heading.text,
                date: heading.date,
                highlights: highlights(in: lines[start..<max(start, end)])
            )
        }
        // Un índice al principio del artículo repite los encabezados sin los cambios debajo.
        return releases.first { !$0.highlights.isEmpty } ?? releases.first
    }

    // MARK: - Encabezados

    private struct Heading {
        let line: Int
        /// Última línea que ocupa el encabezado, si la fecha va en la línea siguiente.
        let lastLine: Int
        let version: SemanticVersion
        let text: String
        let date: Date?
        let isBeta: Bool
    }

    private static func heading(at index: Int, in lines: [HTMLText.Line], isListItem: Bool) -> Heading? {
        let line = lines[index]
        guard line.isListItem == isListItem,
              let match = line.text.firstMatch(of: /(?i)\bv(?:ersion)?\.?\s*(\d+(?:\.\d+)+)/),
              let version = SemanticVersion(String(match.output.1))
        else { return nil }

        let ownDate = date(in: line.text)
        let rest = line.text
            .replacingOccurrences(of: String(match.output.0), with: " ")
            .replacingOccurrences(of: ownDate?.text ?? "", with: " ")
        // Lo que queda tiene que ser poco más que «Firmware» o «COROS PACE 3»; si es una frase, no
        // es un encabezado.
        let words = rest.split { !$0.isLetter && !$0.isNumber }
        guard words.count <= 5 else { return nil }

        let next = index + 1 < lines.endIndex ? date(standingAloneIn: lines[index + 1].text) : nil
        let previous = index > lines.startIndex ? date(standingAloneIn: lines[index - 1].text) : nil
        guard ownDate != nil || next != nil || previous != nil else { return nil }

        return Heading(
            line: index,
            lastLine: ownDate == nil && previous == nil ? index + 1 : index,
            version: version,
            text: String(match.output.1),
            date: ownDate?.date ?? previous ?? next,
            isBeta: words.contains { $0.lowercased() == "beta" }
        )
    }

    private static func highlights(in lines: ArraySlice<HTMLText.Line>) -> [String] {
        let items = lines.filter(\.isListItem)
        let source = items.isEmpty ? Array(lines) : items
        return source
            .map(\.text)
            .filter { date(standingAloneIn: $0) == nil }
            .prefix(maxHighlights)
            .map { $0.count > 180 ? $0.prefix(180).trimmingCharacters(in: .whitespaces) + "…" : $0 }
    }

    // MARK: - Fechas

    /// Fecha en inglés dentro de un texto: «November 25, 2026», «Nov. 25 2026» o «11/25/2026».
    static func date(in text: String) -> (text: String, date: Date)? {
        if let match = text.firstMatch(of: /(?i)\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})\b/),
           let month = months.firstIndex(of: match.output.1.lowercased()),
           let date = date(year: Int(match.output.3), month: month + 1, day: Int(match.output.2)) {
            return (String(match.output.0), date)
        }
        if let match = text.firstMatch(of: /\b(\d{1,2})\/(\d{1,2})\/(\d{4})\b/),
           let date = date(year: Int(match.output.3), month: Int(match.output.1), day: Int(match.output.2)) {
            return (String(match.output.0), date)
        }
        return nil
    }

    /// La fecha de una línea que no contiene nada más, salvo una etiqueta como «Release Date:».
    private static func date(standingAloneIn text: String) -> Date? {
        guard let found = date(in: text) else { return nil }
        let words = text.replacingOccurrences(of: found.text, with: " ").split { !$0.isLetter && !$0.isNumber }
        return words.count <= 2 ? found.date : nil
    }

    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    /// Mediodía en UTC: así el día es el mismo se mire desde donde se mire.
    private static func date(year: Int?, month: Int?, day: Int?) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        guard let date = calendar.date(from: components),
              calendar.dateComponents([.year, .month, .day], from: date) == DateComponents(year: year, month: month, day: day)
        else { return nil }
        return date
    }
}
