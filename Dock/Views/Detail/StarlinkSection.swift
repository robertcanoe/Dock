import SwiftUI

/// Todo lo que cuenta una antena de Starlink. Mientras la ficha está abierta, los números van en vivo.
struct StarlinkSection: View {
    let deviceID: Device.ID
    let dish: StarlinkState

    @Environment(DevicesViewModel.self) private var model
    @State private var monitor = StarlinkMonitor()

    /// Lo último que se supo ya no dice cómo va la conexión ahora.
    private var isStale: Bool { dish.isLost || model.issues[deviceID] != nil }

    var body: some View {
        VStack(spacing: 16) {
            StarlinkNotices(dish: dish)
            StarlinkAccessSection(deviceID: deviceID, dish: dish)
            StarlinkConnectionSection(dish: dish, history: monitor.history, isStale: isStale)
            StarlinkSkySection(status: dish.status, map: monitor.skyMap)
            if !isStale { StarlinkWifiSection(wifi: monitor.wifi, issue: monitor.wifiIssue) }
            StarlinkOutagesSection(history: monitor.history)
            StarlinkDishSection(status: dish.status, history: monitor.history)
            if let plan = monitor.plan { StarlinkPlanSection(plan: plan) }
        }
        .task { await monitor.follow(deviceID, in: model) }
    }
}

/// Lo que va mal o conviene saber, de más a menos grave.
private struct StarlinkNotices: View {
    let dish: StarlinkState

    var body: some View {
        if dish.isLost {
            fault("Starlink no consigue hablar con la antena: está apagada o no le llega la señal.")
        } else if let outage = dish.status.outage {
            fault(outage.cause.explanation)
        }
        if let message = dish.status.suspensionMessage { fault(message) }
        ForEach(dish.isLost ? [] : dish.status.alerts, id: \.self) { alert in
            switch alert.level {
            case .fault: fault(alert.message)
            case .warning: IssueBanner(message: alert.message)
            case .note: note(alert.message)
            }
        }
        if dish.status.isThrottled == true { note("Starlink está limitando la velocidad de tu plan.") }
    }

    private func fault(_ message: String) -> some View { IssueBanner(message: message, tint: DockTheme.danger) }

    private func note(_ message: String) -> some View {
        IssueBanner(message: message, tint: .accentColor, systemImage: "info.circle.fill")
    }
}

/// Por dónde se pregunta a la antena.
private struct StarlinkAccessSection: View {
    let deviceID: Device.ID
    let dish: StarlinkState

    @Environment(DevicesViewModel.self) private var model
    @State private var isSigningIn = false

    var body: some View {
        DetailSection(title: "Cómo conecta Dock", systemImage: "point.3.connected.trianglepath.dotted") {
            Picker("Cómo conecta Dock", selection: access) {
                ForEach(StarlinkAccess.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Label {
                Text(explanation)
            } icon: {
                Image(systemName: symbolName).foregroundStyle(.tint)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            if needsAccount {
                QuickActionButton(title: "Iniciar sesión en Starlink", systemImage: "person.crop.circle") {
                    isSigningIn = true
                }
            }
        }
        .sheet(isPresented: $isSigningIn) { StarlinkSignInSheet() }
    }

    private var access: Binding<StarlinkAccess> {
        Binding(get: { dish.access }, set: { access in Task { await model.setAccess(access, for: deviceID) } })
    }

    private var isReached: Bool { model.issues[deviceID] == nil && !dish.isLost && dish.route != nil }

    private var explanation: String {
        guard isReached else {
            return switch dish.access {
            case .automatic: "Prueba primero en casa y, si la antena no contesta, desde fuera con tu cuenta."
            case .local: "Solo pregunta en casa, con el wifi de Starlink."
            case .remote: "Solo pregunta por internet, con tu cuenta de Starlink."
            }
        }
        return dish.route == .local
            ? "Estás en casa: la antena contesta directamente."
            : "Contesta por internet, a través de tu cuenta de Starlink."
    }

    private var symbolName: String {
        isReached ? dish.route?.symbolName ?? "questionmark.circle" : "magnifyingglass"
    }

    private var needsAccount: Bool {
        dish.access != .local && model.issues[deviceID] != nil
            && (model.starlinkAccount == nil || model.isStarlinkSessionExpired)
    }
}

/// Lo que pasa ahora mismo por la antena y cómo ha ido el último cuarto de hora.
private struct StarlinkConnectionSection: View {
    let dish: StarlinkState
    let history: StarlinkHistory?
    let isStale: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DetailSection(title: "Conexión", systemImage: "speedometer") {
            if isStale {
                Text(dish.lastSeen.map { "Última vez conectada: \($0.formatted(.relative(presentation: .named)))." }
                    ?? "Todavía no se sabe nada de ella.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                    LiveFigure(
                        title: "Bajada", amount: dish.status.download?.bitRate(), systemImage: "arrow.down",
                        tint: DockTheme.firstSeries
                    )
                    LiveFigure(
                        title: "Subida", amount: dish.status.upload?.bitRate(), systemImage: "arrow.up",
                        tint: DockTheme.secondSeries
                    )
                    LiveFigure(title: "Latencia", amount: latency, systemImage: "timer", tint: .secondary)
                    LiveFigure(title: "Actividad", amount: activity, systemImage: "waveform.path.ecg", tint: .secondary)
                }
            }
            if let history, !history.samples.isEmpty {
                StarlinkChart(history: history)
            } else if !isStale {
                ProgressView().frame(maxWidth: .infinity, minHeight: 160)
            }
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(alignment: .leading), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }

    private var latency: (value: String, unit: String)? {
        dish.status.latency.map { ($0.formatted(.number.precision(.fractionLength(0))), "ms") }
    }

    /// Parte del último cuarto de hora en la que ha habido internet. La app de Starlink lo llama igual.
    private var activity: (value: String, unit: String)? {
        (history?.average.loss ?? dish.status.loss).map { loss in
            (((1 - loss) * 100).formatted(.number.precision(.fractionLength(1))), "%")
        }
    }
}

/// Un número grande que cambia mientras se mira.
private struct LiveFigure: View {
    let title: String
    let amount: (value: String, unit: String)?
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(amount?.value ?? "—")
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let unit = amount?.unit {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: amount?.value)
        .accessibilityElement(children: .combine)
    }
}

/// Los ratos sin internet que tiene apuntados la antena.
private struct StarlinkOutagesSection: View {
    let history: StarlinkHistory?

    /// Los de menos tiempo no se notan: se cuentan, pero no se enumeran.
    private static let noticeable: TimeInterval = 2
    private static let limit = 5

    var body: some View {
        if let history {
            let outages = history.outages.filter { $0.duration >= Self.noticeable }
            DetailSection(title: "Cortes", systemImage: "wifi.exclamationmark") {
                if outages.isEmpty {
                    Label("Ninguno\(period(of: history)).", systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(DockTheme.success)
                }
                ForEach(outages.prefix(Self.limit), id: \.self) { OutageRow(outage: $0) }
                if let summary = summary(of: history, noticeable: outages.count) {
                    Text(summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func period(of history: StarlinkHistory) -> String {
        history.outagesSince.map { " en \((-$0.timeIntervalSinceNow).duration())" } ?? " en el último cuarto de hora"
    }

    private func summary(of history: StarlinkHistory, noticeable: Int) -> String? {
        let short = history.outages.count - noticeable
        let parts = [
            noticeable > Self.limit ? "Y otros \(noticeable - Self.limit) más\(period(of: history))." : nil,
            short > 0 ? "Además, \(short == 1 ? "uno" : "\(short)") de menos de dos segundos." : nil
        ]
        let text = parts.compactMap(\.self).joined(separator: " ")
        return text.isEmpty ? nil : text
    }
}

private struct OutageRow: View {
    let outage: StarlinkOutage

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(outage.cause.title)
                    .font(.subheadline.weight(.semibold))
                if let start = outage.start {
                    Text(start, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(outage.duration.duration())
                .font(.subheadline)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Lo que cambia poco: el software, el consumo, el cable…
private struct StarlinkDishSection: View {
    let status: StarlinkStatus
    let history: StarlinkHistory?

    var body: some View {
        DetailSection(title: "Antena", systemImage: "antenna.radiowaves.left.and.right") {
            VStack(spacing: 10) {
                row("Software", status.software)
                row("Actualizaciones", status.update?.title())
                row("Encendida desde hace", status.uptime.map { Double($0).duration() })
                row("Consumo medio", power)
                row("Cable al router", cable)
                row("Deshielo", status.snowMelt?.title)
            }
        }
    }

    private var cable: String? {
        guard let speed = status.cableSpeed, speed > 0 else { return nil }
        let (value, unit) = (Double(speed) * 1e6).bitRate()
        return "\(value) \(unit)"
    }

    private var power: String? {
        guard let watts = history?.average.power, watts > 0 else { return nil }
        let perDay = (watts * 24 / 1000).formatted(.number.precision(.fractionLength(0...1)))
        return "\(watts.formatted(.number.precision(.fractionLength(0)))) W · \(perDay) kWh al día"
    }

    @ViewBuilder
    private func row(_ title: String, _ value: String?) -> some View {
        if let value {
            LabeledContent(title) {
                Text(value).foregroundStyle(.primary).multilineTextAlignment(.trailing)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

/// Plan contratado y datos gastados.
private struct StarlinkPlanSection: View {
    let plan: StarlinkPlan

    var body: some View {
        DetailSection(title: "Plan", systemImage: "doc.text") {
            if let name = plan.name {
                Text(name).font(.headline)
            }
            if let usage = plan.usage {
                VStack(alignment: .leading, spacing: 3) {
                    Text(usage.gigabytes())
                        .font(.title2.weight(.bold))
                    Text(period)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let allowance = plan.allowance {
                    ProgressView(value: min(usage, allowance), total: allowance)
                        .tint(usage < allowance * 0.9 ? Color.accentColor : DockTheme.warning)
                }
            }
        }
    }

    private var period: String {
        let limit = plan.allowance.map { "de \($0.gigabytes())" } ?? "sin límite"
        guard let start = plan.start, let end = plan.end else { return "Gastados este mes, \(limit)" }
        let style = Date.FormatStyle(timeZone: .gmt).day().month(.abbreviated)
        return "Gastados del \(start.formatted(style)) al \(end.formatted(style)), \(limit)"
    }
}

extension StarlinkRoute {
    var symbolName: String {
        switch self {
        case .local: "house.fill"
        case .remote: "globe"
        }
    }
}

private extension StarlinkStatus.SnowMelt {
    var title: String {
        switch self {
        case .automatic: "Automático"
        case .alwaysOn: "Siempre encendido"
        case .off: "Apagado"
        }
    }
}

#Preview {
    DeviceDetailSheet(deviceID: DemoData.starlink().id).dockPreview()
}

#Preview("Oscuro") {
    DeviceDetailSheet(deviceID: DemoData.starlink().id).dockPreview().preferredColorScheme(.dark)
}
