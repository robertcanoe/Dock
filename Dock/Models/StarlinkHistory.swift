import Foundation

/// Los últimos minutos de la conexión y los cortes que ha habido.
struct StarlinkHistory: Hashable, Sendable {
    /// Un segundo de conexión o la media de varios.
    struct Sample: Hashable, Sendable {
        /// Hace cuántos segundos.
        var age = 0
        /// En milisegundos, o `nil` si internet no contestó.
        var latency: Double?
        /// Parte de los datos que se perdió, de 0 a 1.
        var loss = 0.0
        /// En bits por segundo.
        var download = 0.0
        var upload = 0.0
        /// En vatios.
        var power = 0.0
    }

    /// Una por segundo, de la más antigua a la más reciente.
    var samples: [Sample] = []
    /// Del más reciente al más antiguo.
    var outages: [StarlinkOutage] = []
    /// Desde cuándo lleva la cuenta de los cortes.
    var outagesSince: Date?
}

extension StarlinkHistory {
    /// La antena guarda los segundos en una rueda: cuando se llena, los nuevos pisan a los más antiguos.
    init(_ answer: ProtobufMessage) {
        let download = answer.decimals(1003)
        let written = answer.integer(1) ?? download.count
        let count = min(written, download.count)
        let (loss, latency) = (answer.decimals(1001), answer.decimals(1002))
        let (upload, power) = (answer.decimals(1004), answer.decimals(1010))
        samples = (0..<count).map { index in
            let position = (written - count + index) % download.count
            func value(_ values: [Float]) -> Double {
                values.indices.contains(position) && values[position].isFinite ? Double(values[position]) : 0
            }
            let lost = value(loss)
            let answered = lost < 1 && value(latency) > 0
            return Sample(
                age: count - 1 - index, latency: answered ? value(latency) : nil, loss: lost,
                download: value(download), upload: value(upload), power: value(power)
            )
        }

        let log = answer.message(1011)
        outagesSince = log?.integer(2).map { Date(timeIntervalSince1970: Double($0) / 1e9) }
        // El registro llega más atrás que la lista de cortes, pero no todas las antenas lo tienen.
        let found = log?.messages(1).compactMap(StarlinkOutage.init(event:))
            ?? answer.messages(1009).map { StarlinkOutage($0, startsAt: 2, since: StarlinkOutage.gpsEpoch) }
        outages = found.sorted { ($0.start ?? .distantPast) > ($1.start ?? .distantPast) }
    }

    /// Medias de cada `seconds`, para que una gráfica se lea bien.
    func averages(every seconds: Int) -> [Sample] {
        Dictionary(grouping: samples) { $0.age / seconds }.map { group, samples in
            var average = Self.average(of: samples)
            average.age = group * seconds
            return average
        }.sorted { $0.age > $1.age }
    }

    var average: Sample { Self.average(of: samples) }

    private static func average(of samples: [Sample]) -> Sample {
        guard !samples.isEmpty else { return Sample() }
        func mean(_ values: [Double]) -> Double { values.reduce(0, +) / Double(values.count) }
        let latencies = samples.compactMap(\.latency)
        return Sample(
            latency: latencies.isEmpty ? nil : mean(latencies), loss: mean(samples.map(\.loss)),
            download: mean(samples.map(\.download)), upload: mean(samples.map(\.upload)),
            power: mean(samples.map(\.power))
        )
    }
}
