import dnssd
import Foundation
import Network
import Observation
import os

/// Busca con `NWBrowser` los equipos que anuncian acceso remoto o carpetas compartidas.
@MainActor
@Observable
final class BonjourBrowser: LocalNetworkBrowsing {
    /// Tipos de servicio que se buscan. Tienen que estar también en `NSBonjourServices`.
    nonisolated static let types: [(type: String, service: RemoteService.Kind?)] = [
        ("_ssh._tcp", .ssh),
        ("_rfb._tcp", .vnc),
        ("_smb._tcp", nil),
        ("_workstation._tcp", nil)
    ]

    private(set) var status: LocalNetworkStatus = .idle
    /// Equipos vistos en cada tipo de servicio: nombre para mostrar y nombre exacto del servicio.
    private var found: [String: [String: String]] = [:]

    @ObservationIgnored private var browsers: [NWBrowser] = []

    var hosts: [NearbyHost] {
        var hosts: [String: NearbyHost] = [:]
        for (type, service) in Self.types {
            for name in (found[type] ?? [:]).keys {
                hosts[name, default: NearbyHost(name: name)].services.formUnion(service.map { [$0] } ?? [])
            }
        }
        return hosts.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func start() {
        stop()
        found = [:]
        status = .browsing
        browsers = Self.types.map { type, _ in
            let browser = NWBrowser(for: .bonjour(type: type, domain: nil), using: .tcp)
            browser.stateUpdateHandler = { [weak self] state in
                let status = Self.status(for: state)
                MainActor.assumeIsolated {
                    if let status { self?.status = status }
                }
            }
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                let names = Self.names(in: results)
                MainActor.assumeIsolated { self?.found[type] = names }
            }
            browser.start(queue: .main)
            return browser
        }
    }

    func stop() {
        browsers.forEach { $0.cancel() }
        browsers = []
    }

    func resolveAddress(of host: NearbyHost) async -> String? {
        for (type, _) in Self.types {
            if let service = found[type]?[host.name],
               let hostname = await BonjourResolver.hostname(ofService: service, type: type) {
                return hostname
            }
        }
        return nil
    }

    private nonisolated static func status(for state: NWBrowser.State) -> LocalNetworkStatus? {
        switch state {
        case .ready: .browsing
        case .waiting(.dns(let code)) where Int(code) == kDNSServiceErr_PolicyDenied: .denied
        case .failed(.dns(let code)) where Int(code) == kDNSServiceErr_PolicyDenied: .denied
        case .failed: .failed
        default: nil
        }
    }

    private nonisolated static func names(in results: Set<NWBrowser.Result>) -> [String: String] {
        results.reduce(into: [:]) { names, result in
            guard case .service(let service, _, _, _) = result.endpoint else { return }
            // `_workstation._tcp` añade la dirección MAC al nombre: «raspberrypi [b8:27:eb:…]».
            names[service.replacing(/\s*\[[0-9a-fA-F:]+\]$/, with: "")] = service
        }
    }
}

/// Traduce un servicio Bonjour al nombre `.local` del equipo que lo ofrece.
///
/// `NWBrowser` solo da el nombre del servicio («MacBook Pro de Ana») y `NWConnection` lo resuelve a
/// una IP que cambia con el router. El nombre de equipo, que es estable, lo da `DNSServiceResolve`.
enum BonjourResolver {
    static func hostname(ofService name: String, type: String, timeout: Duration = .seconds(5)) async -> String? {
        let request = Request()
        return await withCheckedContinuation { continuation in
            request.start(name: name, type: type, timeout: timeout, continuation)
        }
    }

    /// Petición en curso. Todo su estado se toca en su cola, que es también la que usa `dnssd`.
    private final class Request: @unchecked Sendable {
        private let queue = DispatchQueue(label: "com.robertcanoe.Dock.bonjour-resolver")
        private var service: DNSServiceRef?
        private var continuation: CheckedContinuation<String?, Never>?

        func start(
            name: String, type: String, timeout: Duration, _ continuation: CheckedContinuation<String?, Never>
        ) {
            queue.async { [self] in
                self.continuation = continuation
                let callback: DNSServiceResolveReply = { _, _, _, error, _, target, _, _, _, context in
                    guard let context else { return }
                    let request = Unmanaged<Request>.fromOpaque(context).takeUnretainedValue()
                    let hostname = error == kDNSServiceErr_NoError ? target.map { String(cString: $0) } : nil
                    request.finish(hostname)
                }
                let error = DNSServiceResolve(
                    &service, 0, 0, name, type, "local.", callback, Unmanaged.passUnretained(self).toOpaque()
                )
                guard error == kDNSServiceErr_NoError, let service else { return finish(nil) }
                DNSServiceSetDispatchQueue(service, queue)
                // El temporizador retiene la petición, así que sigue viva mientras `dnssd` tenga su puntero.
                queue.asyncAfter(deadline: .now() + timeout / .seconds(1)) { self.finish(nil) }
            }
        }

        private func finish(_ hostname: String?) {
            if let service { DNSServiceRefDeallocate(service) }
            service = nil
            continuation?.resume(returning: RemoteHost.normalizedAddress(hostname))
            continuation = nil
        }
    }
}
