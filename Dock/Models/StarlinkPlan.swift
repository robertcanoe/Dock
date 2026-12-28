import Foundation

/// Plan contratado con Starlink y lo que se ha gastado este mes.
struct StarlinkPlan: Hashable, Sendable {
    /// «Residencial», «Itinerancia»…, como lo llama Starlink.
    var name: String?
    /// Gigas gastados en el periodo en curso.
    var usage: Double?
    /// Gigas que entran en el plan, o `nil` si no tiene límite.
    var allowance: Double?
    var start: Date?
    var end: Date?
}

extension StarlinkPlan {
    /// Con esta cifra dice Starlink que un plan es ilimitado.
    private static let unlimited = 100_000.0

    /// `line` es el contrato y `usage`, sus datos de cada mes, si se han podido leer.
    init(line: JSONValue, usage: JSONValue?) {
        name = line["subscription"]?["productDescription"]?.text
        let content = usage?["content"]
        // Los meses vienen del más antiguo al más reciente.
        let cycle = content?["billingCyclesAnnotated"]?.list?.last
        self.usage = cycle?["totalAmountGB"]?.number
        start = cycle?["startDate"]?.date
        end = cycle?["endDate"]?.date
        let limit = content?["servicePlan"]?["usageLimitGB"]?.number ?? 0
        allowance = limit > 0 && limit < Self.unlimited ? limit : nil
    }
}

private extension JSONValue {
    /// Fecha escrita como `2026-12-01T00:00:00Z`, con o sin zona horaria.
    var date: Date? { text.flatMap { try? Date(String($0.prefix(19)) + "Z", strategy: .iso8601) } }
}
