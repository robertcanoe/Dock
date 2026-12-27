import Foundation

/// Versión comparable número a número: `18.6.2`, `V3.1908.0`, `26.3 (a)`.
///
/// Acepta texto con adornos («iPadOS 18.6», «V 3.0808.0») y trata como iguales las versiones que
/// solo difieren en ceros finales, porque Apple publica `26` y `26.0` indistintamente.
struct SemanticVersion: Hashable, Sendable {
    /// Componentes numéricos sin ceros finales.
    let components: [Int]
    /// Letra de las mejoras de seguridad en segundo plano de Apple: la `a` de `26.3 (a)`.
    let supplement: String

    init?(_ text: String) {
        // Se queda con el bloque de más componentes: en «PACE 3 V3.1908.0» la versión no es el 3.
        let candidates = text.matches(of: /(\d+(?:\.\d+)*)(?:\s*\(([A-Za-z])\))?/).map { match in
            (numbers: match.output.1.split(separator: ".").compactMap { Int($0) }, letter: match.output.2)
        }
        guard let best = candidates.max(by: { $0.numbers.count < $1.numbers.count }),
              !best.numbers.isEmpty
        else { return nil }

        var numbers = best.numbers
        while numbers.count > 1, numbers.last == 0 { numbers.removeLast() }
        components = numbers
        supplement = best.letter.map { $0.lowercased() } ?? ""
    }
}

extension SemanticVersion: Comparable {
    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        lhs.components == rhs.components
            ? lhs.supplement < rhs.supplement
            : lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}
