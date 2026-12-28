import Foundation

/// Algo que el robot pide mirar, explicado para quien lo tiene en casa.
struct VacuumProblem: Hashable, Sendable {
    let code: Int
    let message: String
    /// No puede seguir. Si no, es solo un aviso: queda poca agua, la bolsa está llena…
    let isFault: Bool

    /// `nil` si el código no dice nada útil.
    init?(code: Int) {
        guard code > 0, !Self.ignored.contains(code) else { return nil }
        self.code = code
        isFault = !Self.warnings.contains(code)
        message = Self.messages.first { $0.codes.contains(code) }?.text
            ?? "Pide que lo mires. En la app de Dreamehome verás qué le pasa (código \(code))."
    }

    /// Quitar la mopa, que es parte de su lavado, y los dos códigos de «desconocido».
    private static let ignored: Set = [68, 84, 122]

    private static let warnings: Set = [
        9, 10, 20, 47, 51, 56, 70, 71, 72, 75, 82, 85, 107, 114, 116, 117, 118, 121, 123, 129, 213, 214
    ]

    private static let messages: [(codes: Set<Int>, text: String)] = [
        ([1, 6], "Tiene las ruedas en el aire. Ponlo en el suelo y vuelve a empezar."),
        ([2], "El sensor de escalones está sucio o hay un desnivel cerca."),
        ([3, 5], "El parachoques está atascado. Límpialo y dale unos toques suaves."),
        ([4], "Está inclinado. Ponlo en un sitio llano."),
        ([8], "Falta el depósito de polvo."),
        ([9], "Falta el depósito de agua."),
        ([10, 107, 116, 213], "Queda poca agua limpia."),
        ([11, 14, 51], "El filtro está sucio o húmedo."),
        ([12], "El cepillo principal está enredado."),
        ([13], "El cepillo lateral está enredado."),
        ([15, 16, 31, 32, 228], "Tiene una rueda atascada."),
        ([17, 18, 47, 61, 62, 63, 64, 80, 81, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 200, 226],
         "Está atascado o tiene el camino cortado. Llévalo a un sitio despejado."),
        ([19, 1000], "No encuentra la base."),
        ([20, 75], "Le queda poca batería."),
        ([21], "No puede cargar. Limpia los contactos de la base y los suyos."),
        ([24, 26, 54, 56, 57], "Tiene un sensor sucio. Límpialo."),
        ([28, 117], "La base no tiene corriente."),
        ([29], "La batería está demasiado fría o caliente. Espera un rato."),
        ([48, 49, 79, 217], "El láser está atascado o tapado."),
        ([59, 65, 66, 67, 78], "Está en una zona prohibida. Llévalo a otro sitio."),
        ([69, 70, 71, 72, 74, 85, 126, 201, 202, 215], "Revisa las mopas: se han soltado o no giran."),
        ([82], "El suelo resbala demasiado."),
        ([101, 104, 121], "La bolsa de polvo está llena o el conducto, atascado."),
        ([102, 103], "La base está abierta o no tiene bolsa."),
        ([105], "Falta el depósito de agua limpia de la base."),
        ([76, 86, 106, 108, 118, 214], "El depósito de agua sucia está lleno o mal puesto."),
        ([111, 112, 114, 119, 124], "Limpia la bandeja donde se lavan las mopas.")
    ]
}
