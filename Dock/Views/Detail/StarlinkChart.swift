import Charts
import SwiftUI

/// Último cuarto de hora de la conexión. Al pasar el dedo por la gráfica se ven los valores de ese momento.
struct StarlinkChart: View {
    enum Metric: String, CaseIterable, Identifiable {
        case speed
        case latency
        case power

        var id: Self { self }

        var title: String {
            switch self {
            case .speed: "Velocidad"
            case .latency: "Latencia"
            case .power: "Consumo"
            }
        }

        var unit: String { Self.units[self] ?? "" }

        private static let units: [Metric: String] = [.speed: "Mb/s", .latency: "ms", .power: "W"]
    }

    let history: StarlinkHistory

    @State private var metric = Metric.speed
    /// Minuto que se está tocando: de −15 a 0, que es ahora.
    @State private var selection: Double?

    private static let minutes = -15.0...0
    /// Segundos que resume cada punto.
    private static let step = 10

    var body: some View {
        let points = history.averages(every: Self.step)
        VStack(alignment: .leading, spacing: 10) {
            Picker("Qué se ve en la gráfica", selection: $metric) {
                ForEach(Metric.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            legend
            chart(points)
            Text(selected(in: points).map(description) ?? averages)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
        }
    }

    // MARK: - Gráfica

    private func chart(_ points: [StarlinkHistory.Sample]) -> some View {
        Chart {
            ForEach(cuts, id: \.self) { minute in
                RuleMark(x: .value("Corte", minute))
                    .foregroundStyle(DockTheme.danger)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            ForEach(lines(points)) { line in
                ForEach(line.points, id: \.minute) { point in
                    marks(for: point, in: line)
                }
            }
            if let selected = selected(in: points) {
                RuleMark(x: .value("Momento", selected.minute))
                    .foregroundStyle(.primary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartXScale(domain: Self.minutes)
        .chartXSelection(value: $selection)
        .chartXAxis {
            AxisMarks(values: [-15.0, -10, -5, 0]) { mark in
                let minute = mark.as(Double.self) ?? 0
                AxisGridLine().foregroundStyle(.primary.opacity(0.1))
                AxisValueLabel(anchor: minute == 0 ? .topTrailing : minute == -15 ? .topLeading : .top) {
                    Text(minute == 0 ? "Ahora" : "−\(Int(-minute)) min")
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(.primary.opacity(0.1))
                AxisValueLabel()
            }
        }
        .frame(height: 150)
        .accessibilityLabel("\(metric.title) de los últimos 15 minutos")
        .accessibilityValue(averages)
    }

    @ChartContentBuilder
    private func marks(for point: Line.Point, in line: Line) -> some ChartContent {
        if line.isFilled {
            AreaMark(
                x: .value("Minuto", point.minute), yStart: .value("Base", 0), yEnd: .value(line.name, point.value),
                series: .value("Tramo", line.id)
            )
            .foregroundStyle(
                .linearGradient(
                    colors: [line.tint.opacity(0.3), line.tint.opacity(0.03)], startPoint: .top, endPoint: .bottom
                )
            )
        }
        LineMark(
            x: .value("Minuto", point.minute), y: .value(line.name, point.value), series: .value("Tramo", line.id)
        )
        .foregroundStyle(line.tint)
        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }

    /// Tramo seguido de una línea: donde no hubo respuesta, la línea se corta.
    private struct Line: Identifiable {
        struct Point {
            let minute: Double
            let value: Double
        }

        let id: String
        let name: String
        let tint: Color
        var isFilled = true
        var points: [Point] = []
    }

    private func lines(_ points: [StarlinkHistory.Sample]) -> [Line] {
        switch metric {
        case .speed:
            line("Bajada", DockTheme.firstSeries, points) { $0.download / 1e6 }
                + line("Subida", DockTheme.secondSeries, isFilled: false, points) { $0.upload / 1e6 }
        case .latency:
            line("Latencia", DockTheme.firstSeries, points, \.latency)
        case .power:
            line("Consumo", DockTheme.firstSeries, points, \.power)
        }
    }

    private func line(
        _ name: String, _ tint: Color, isFilled: Bool = true, _ points: [StarlinkHistory.Sample],
        _ value: (StarlinkHistory.Sample) -> Double?
    ) -> [Line] {
        points.split { value($0) == nil }.enumerated().map { index, run in
            Line(
                id: "\(name) \(index)", name: name, tint: tint, isFilled: isFilled,
                points: run.map { Line.Point(minute: $0.minute, value: value($0) ?? 0) }
            )
        }
    }

    /// Cortes que caen dentro de la gráfica.
    private var cuts: [Double] {
        history.outages.compactMap(\.start).map { $0.timeIntervalSinceNow / 60 }.filter(Self.minutes.contains)
    }

    // MARK: - Texto

    private var legend: some View {
        HStack(alignment: .top, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { keys }
                VStack(alignment: .leading, spacing: 4) { keys }
            }
            Spacer(minLength: 0)
            Text(metric.unit)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var keys: some View {
        if metric == .speed {
            key("Bajada", DockTheme.firstSeries)
            key("Subida", DockTheme.secondSeries)
        }
        if !cuts.isEmpty { key("Corte", DockTheme.danger) }
    }

    private func key(_ title: String, _ tint: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(tint).frame(width: 12, height: 3)
            Text(title).lineLimit(1)
        }
    }

    private func selected(in points: [StarlinkHistory.Sample]) -> StarlinkHistory.Sample? {
        selection.flatMap { minute in points.min { abs($0.minute - minute) < abs($1.minute - minute) } }
    }

    private func description(of sample: StarlinkHistory.Sample) -> String {
        "Hace \(Double(sample.age).duration()): \(values(of: sample))"
    }

    private var averages: String { "De media, \(values(of: history.average))" }

    private func values(of sample: StarlinkHistory.Sample) -> String {
        func rate(_ bits: Double) -> String {
            let (value, unit) = bits.bitRate()
            return "\(value) \(unit)"
        }
        return switch metric {
        case .speed:
            "\(rate(sample.download)) de bajada y \(rate(sample.upload)) de subida."
        case .latency:
            (sample.latency.map { "\($0.formatted(.number.precision(.fractionLength(0)))) ms" } ?? "sin respuesta")
                + (sample.loss > 0 ? " y un \(sample.loss.share()) perdido." : ".")
        case .power:
            "\(sample.power.formatted(.number.precision(.fractionLength(0)))) W."
        }
    }
}

private extension StarlinkHistory.Sample {
    /// Lugar en la gráfica.
    var minute: Double { -Double(age) / 60 }
}

#Preview {
    StarlinkChart(history: DemoData.starlinkHistory()).padding()
}
