import Foundation
import Testing
@testable import Dock

struct RemoteHostTests {
    private let host = RemoteHost(
        kind: .windows, tailscaleAddress: "pc.tail1234.ts.net", localAddress: "pc.local", username: "ana"
    )

    @Test(arguments: [
        ("MacBook Pro de Ana", RemoteHost.Kind.mac),
        ("iMac del salón", .mac),
        ("raspberrypi", .raspberryPi),
        ("DESKTOP-4F2A9KQ", .windows),
        ("servidor", .linux)
    ])
    func nearbyHostSuggestsItsSystem(name: String, kind: RemoteHost.Kind) {
        #expect(NearbyHost(name: name).likelyKind == kind)
    }

    @Test func routesFollowThePriority() {
        var host = host
        #expect(host.endpoints.map(\.address) == ["pc.tail1234.ts.net", "pc.local"])
        host.priority = .localFirst
        #expect(host.endpoints.map(\.address) == ["pc.local", "pc.tail1234.ts.net"])
        host.localAddress = nil
        #expect(host.endpoints.map(\.route) == [.tailscale])
    }

    @Test func quickAccessUsesTheRouteThatAnswered() {
        var host = host
        let ssh = RemoteService(kind: .ssh)
        #expect(host.url(for: ssh)?.absoluteString == "ssh://ana@pc.tail1234.ts.net:22")
        host.status = HostStatus(route: .local)
        #expect(host.url(for: ssh)?.absoluteString == "ssh://ana@pc.local:22")
        host.status = HostStatus(route: nil)
        #expect(host.url(for: ssh)?.absoluteString == "ssh://ana@pc.tail1234.ts.net:22")
    }

    @Test(arguments: [
        (RemoteService(kind: .ssh, port: 2222), "192.168.1.20", nil, "ssh://192.168.1.20:2222"),
        (RemoteService(kind: .vnc), "mac.local", "ana", "vnc://ana@mac.local:5900"),
        (RemoteService(kind: .vnc), "fd7a::1", nil, "vnc://[fd7a::1]:5900"),
        (RemoteService(kind: .ssh), "pc.local", "ana maría", "ssh://ana%20mar%C3%ADa@pc.local:22"),
        (RemoteService(kind: .web, port: 8123), "pi.local", "ana", "http://pi.local:8123"),
        (RemoteService(kind: .web, port: 443), "pi.local", nil, "https://pi.local:443"),
        (RemoteService(kind: .rdp), "pc.local", nil, "rdp://full%20address=s%3Apc.local%3A3389"),
        (RemoteService(kind: .rdp, port: 3390), "192.168.1.20", "ana",
         "rdp://full%20address=s%3A192.168.1.20%3A3390&username=s%3Aana"),
        (RemoteService(kind: .rdp), "fd7a::1", "CASA\\ana maría",
         "rdp://full%20address=s%3A%5Bfd7a%3A%3A1%5D%3A3389&username=s%3ACASA%5Cana%20mar%C3%ADa")
    ] as [(RemoteService, String, String?, String)])
    func buildsTheURLOfEachService(service: RemoteService, address: String, username: String?, url: String) {
        #expect(service.url(address: address, username: username)?.absoluteString == url)
    }

    @Test(arguments: [
        ("  pc.local ", "pc.local"),
        ("ssh://ana@pc.local:22/", "pc.local"),
        ("https://pi.tail1234.ts.net/panel?x=1", "pi.tail1234.ts.net"),
        ("192.168.1.20:5900", "192.168.1.20"),
        ("[fd7a:115c::1]:22", "fd7a:115c::1"),
        ("fd7a:115c::1", "fd7a:115c::1"),
        ("pc.tail1234.ts.net.", "pc.tail1234.ts.net")
    ])
    func keepsOnlyTheHostOfAPastedAddress(text: String, expected: String) {
        #expect(RemoteHost.normalizedAddress(text) == expected)
    }

    @Test(arguments: ["", "   ", "mi pc", "pc;rm -rf", "://", nil] as [String?])
    func rejectsUnusableAddresses(text: String?) {
        #expect(RemoteHost.normalizedAddress(text) == nil)
    }

    /// Con Tailscale desconectado en el iPhone, Dock usa la red local sin que se sepa por qué.
    @Test func aSilentTailscaleIsNoticed() {
        var host = host
        #expect(!host.isTailscaleSilent, "Todavía no se ha comprobado")
        host.status = HostStatus(route: .tailscale)
        #expect(!host.isTailscaleSilent)
        host.status = HostStatus(route: .local)
        #expect(host.isTailscaleSilent)
        host.priority = .localFirst
        #expect(!host.isTailscaleSilent, "Ha contestado la local y Tailscale no se ha probado")
        host.status = HostStatus(route: nil)
        #expect(host.isTailscaleSilent)
        host.tailscaleAddress = nil
        #expect(!host.isTailscaleSilent)
    }

    @Test func cleanUpDropsInvalidPorts() {
        var host = host
        host.services = [RemoteService(kind: .ssh, port: 0), RemoteService(kind: .vnc, port: 70_000), RemoteService(kind: .web)]
        #expect(host.cleanedUp().services.map(\.kind) == [.web])
    }
}

struct DeviceFormTests {
    @Test func computersNeedAUsableAddress() {
        var device = Device.draft(.computer)
        #expect(device.formIssue != nil)
        device.host?.localAddress = "mi pc"
        #expect(device.formIssue != nil)
        device.host?.tailscaleAddress = "pc.tail1234.ts.net"
        #expect(device.formIssue == nil)
    }

    @Test func otherDevicesCanBeCompletedLater() {
        #expect(Device.draft(.iPad).formIssue == nil)
        var watch = Device.draft(.corosWatch)
        #expect(watch.formIssue == nil)
        watch.coros?.customNotesURL = "http://example.org"
        #expect(watch.formIssue != nil)
    }
}

struct NetworkCheckServiceTests {
    /// Responde según la dirección y el puerto; lo que no conoce, no contesta.
    private struct StubProber: PortProbing {
        var answers: [String: PortProbe]

        func probe(address: String, port: Int, timeout: Duration) async -> PortProbe {
            answers["\(address):\(port)"] ?? .noResponse
        }
    }

    private let host = RemoteHost(tailscaleAddress: "pc.ts.net", localAddress: "pc.local")

    @Test func prefersTheFirstRouteThatAnswers() async {
        let service = NetworkCheckService(prober: StubProber(answers: [
            "pc.ts.net:22": .open(latency: 0.030),
            "pc.ts.net:5900": .open(latency: 0.012),
            "pc.local:22": .open(latency: 0.001)
        ]))
        let status = await service.check(host)
        #expect(status.route == .tailscale)
        #expect(status.latency == 0.012)
        #expect(status.ports == [22: .open, 5900: .open])
    }

    @Test func fallsBackToTheOtherRoute() async {
        let service = NetworkCheckService(prober: StubProber(answers: ["pc.local:22": .open(latency: 0.002)]))
        let status = await service.check(host)
        #expect(status.route == .local)
        #expect(status.ports == [22: .open, 5900: .noResponse])
    }

    @Test func aRefusedConnectionMeansTheComputerIsOn() async {
        let service = NetworkCheckService(prober: StubProber(answers: ["pc.ts.net:22": .refused]))
        let status = await service.check(host)
        #expect(status.isOnline)
        #expect(status.latency == nil)
        #expect(status.ports[22] == .closed)
    }

    @Test func reportsOfflineAndMissingPermission() async {
        let silent = await NetworkCheckService(prober: StubProber(answers: [:])).check(host)
        #expect(!silent.isOnline)
        #expect(!silent.isLocalNetworkDenied)

        let denied = await NetworkCheckService(prober: StubProber(answers: ["pc.local:22": .localNetworkDenied])).check(host)
        #expect(!denied.isOnline)
        #expect(denied.isLocalNetworkDenied)
    }

    @Test func withoutServicesItStillChecksWhetherTheHostAnswers() async {
        var host = host
        host.services = []
        let status = await NetworkCheckService(prober: StubProber(answers: ["pc.ts.net:22": .refused])).check(host)
        #expect(status.isOnline)
    }
}
