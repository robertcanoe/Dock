import Foundation
import Testing
@testable import Dock

struct UpdateAlertTests {
    private func iPhone(installed: String?, latest: String) -> Device {
        Device(
            type: .iPhone, name: "Mi iPhone", modelIdentifier: "iPhone17,1", installedVersion: installed,
            update: UpdateInfo(latestVersion: latest)
        )
    }

    @Test func aNewVersionIsAnnounced() throws {
        let device = iPhone(installed: "27.3.1", latest: "27.4")
        let alert = try #require(device.alert(since: UpdateInfo(latestVersion: "27.3.1")))
        #expect(alert.deviceID == device.id)
        #expect(alert.title == "iOS 27.4 disponible")
        #expect(alert.body.contains("Mi iPhone"))
    }

    @Test(arguments: [
        ("27.3.1", "27.4", nil),        // primera comprobación
        ("27.3.1", "27.4", "27.4"),     // ya se conocía
        ("27.4", "27.4", "27.3.1"),     // ya está instalada
        ("27.3", "27.3.1", "27.4"),     // Apple ha retirado la más nueva
        (nil, "27.4", "27.3.1")         // sin configurar
    ] as [(String?, String, String?)])
    func anythingElseIsNot(installed: String?, latest: String, previous: String?) {
        let device = iPhone(installed: installed, latest: latest)
        #expect(device.alert(since: previous.map { UpdateInfo(latestVersion: $0) }) == nil)
    }

    @Test(arguments: [
        // A las 9:00 de California, la siguiente es justo después de la hora a la que publica Apple.
        ("2026-12-27T17:00:00Z", "2026-12-27T18:05:00Z"),
        // En verano cambia la diferencia horaria.
        ("2026-07-01T16:00:00Z", "2026-07-01T17:05:00Z"),
        // Después, al cabo de cuatro horas.
        ("2026-12-27T18:06:00Z", "2026-12-27T22:06:00Z")
    ])
    func nextCheckFollowsAppleReleases(now: String, next: String) throws {
        let now = try Date(now, strategy: .iso8601)
        #expect(UpdateSchedule.nextCheck(after: now) == (try Date(next, strategy: .iso8601)))
    }
}
