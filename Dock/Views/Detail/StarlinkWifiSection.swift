import SwiftUI

/// El wifi de Starlink: sus routers, lo que hay conectado y lo que está gastando cada aparato.
struct StarlinkWifiSection: View {
    let wifi: StarlinkWifi?
    /// Por qué no se sabe qué hay conectado.
    let issue: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isExpanded = false

    private static let limit = 5

    var body: some View {
        DetailSection(title: "Wifi", systemImage: "wifi") {
            if let wifi {
                Text(Self.count(wifi.clients.count))
                    .font(.headline)
                if !wifi.networks.isEmpty {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                    layout {
                        ForEach(wifi.networks, id: \.self) { network in
                            NetworkTile(network: network, clients: wifi.clients(in: network))
                        }
                    }
                }
                if wifi.routers.count > 1 {
                    ForEach(wifi.routers) { RouterRow(router: $0, clients: wifi.clients(of: $0)) }
                }
                if !wifi.clients.isEmpty { Divider() }
                ForEach(isExpanded ? wifi.clients : Array(wifi.clients.prefix(Self.limit))) { client in
                    ClientRow(client: client, network: wifi.network(of: client), router: wifi.router(of: client))
                }
                if wifi.clients.count > Self.limit {
                    Button(isExpanded ? "Ver menos" : "Ver los \(wifi.clients.count)") {
                        withAnimation(.snappy) { isExpanded.toggle() }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            } else if let issue {
                Text(issue)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }

    fileprivate static func count(_ clients: Int) -> String {
        clients == 1 ? "1 aparato conectado" : "\(clients) aparatos conectados"
    }
}

/// Una de las redes, con su banda y cuántos la usan.
private struct NetworkTile: View {
    let network: StarlinkNetwork
    let clients: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(network.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("\(bands) · \(clients) \(clients == 1 ? "aparato" : "aparatos")")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("\(network.name), \(bands), \(StarlinkWifiSection.count(clients))")
    }

    /// Las dos de 5 GHz se dicen una vez.
    private var bands: String {
        var titles: [String] = []
        for title in network.links.map(\.title) where !titles.contains(title) { titles.append(title) }
        return titles.isEmpty ? "Wifi" : titles.joined(separator: " y ")
    }
}

private struct RouterRow: View {
    let router: StarlinkRouter
    let clients: Int

    var body: some View {
        ItemRow(icon: "wifi.router", tint: router.isMissing ? DockTheme.danger : .accentColor, title: router.name) {
            if router.isMissing {
                Text("No contesta. Comprueba que está enchufado.")
            } else {
                if let signal = router.signal { Image(systemName: "wifi", variableValue: signal.signalStrength) }
                Text(StarlinkWifiSection.count(clients))
            }
        } trailing: {}
    }
}

private struct ClientRow: View {
    let client: StarlinkClient
    let network: StarlinkNetwork?
    let router: StarlinkRouter?

    /// Por debajo de esto solo está en contacto con el router.
    private static let noticeable = 5e4

    var body: some View {
        ItemRow(icon: client.icon, title: client.name) {
            if let signal = client.signal { Image(systemName: "wifi", variableValue: signal.signalStrength) }
            Text([network?.name ?? client.link?.title, router?.name].compactMap(\.self).joined(separator: " · "))
                .lineLimit(1)
        } trailing: {
            if client.isPaused {
                Text("En pausa")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DockTheme.warning)
            } else if client.traffic >= Self.noticeable {
                VStack(alignment: .trailing, spacing: 1) {
                    rate(client.download, "arrow.down", DockTheme.firstSeries)
                    rate(client.upload, "arrow.up", DockTheme.secondSeries)
                }
            }
        }
    }

    private func rate(_ bits: Double, _ systemImage: String, _ tint: Color) -> some View {
        let (value, unit) = bits.bitRate()
        return HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.bold))
                .foregroundStyle(tint)
            Text("\(value) \(unit)")
                .font(.caption)
                .monospacedDigit()
        }
        .fixedSize()
    }
}

/// Icono, nombre, un detalle debajo y, a la derecha, lo que haga falta.
private struct ItemRow<Detail: View, Trailing: View>: View {
    let icon: String
    var tint = Color.accentColor
    let title: String
    @ViewBuilder let detail: Detail
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(tint)
                .frame(minWidth: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 4) { detail }
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            trailing
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    StarlinkWifiSection(wifi: DemoData.starlinkWifi(), issue: nil)
        .padding()
        .background { DockBackground() }
}
