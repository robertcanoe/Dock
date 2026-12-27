import Foundation
import Testing
@testable import Dock

struct DeviceAlertTests {
    private func iPhone(installed: String?, latest: String) -> Device {
        Device(
            type: .iPhone, name: "Mi iPhone", modelIdentifier: "iPhone17,1", installedVersion: installed,
            update: UpdateInfo(latestVersion: latest)
        )
    }

    @Test func aNewVersionIsAnnounced() throws {
        let device = iPhone(installed: "27.3.1", latest: "27.4")
        let alert = try #require(device.updateAlert(since: UpdateInfo(latestVersion: "27.3.1")))
        #expect(alert.id == device.id.uuidString)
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
        #expect(device.updateAlert(since: previous.map { UpdateInfo(latestVersion: $0) }) == nil)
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
        #expect(CheckSchedule.nextCheck(after: now, watchingHome: false) == (try Date(next, strategy: .iso8601)))
    }

    @Test func theHomeIsCheckedMoreOften() throws {
        let now = try Date("2026-12-27T20:00:00Z", strategy: .iso8601)
        #expect(CheckSchedule.nextCheck(after: now, watchingHome: true) == now.addingTimeInterval(3600))
        // La hora a la que publica Apple sigue mandando si llega antes.
        let morning = try Date("2026-12-27T17:30:00Z", strategy: .iso8601)
        #expect(CheckSchedule.nextCheck(after: morning, watchingHome: true) == morning.addingTimeInterval(35 * 60))
    }

    // MARK: Aparatos de casa

    private func home(_ online: [String: Bool]) -> [Device] {
        online.sorted { $0.key < $1.key }.enumerated().map { index, item in
            Device(
                id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(index))), type: .smartHome, name: item.key,
                home: SmartHomeState(tuyaID: item.key, category: "", kind: .other, isOnline: item.value)
            )
        }
    }

    @Test func aDeviceThatStopsAnsweringIsAnnounced() throws {
        let before = home(["Luz": true, "Timbre": true])
        let alert = try #require(home(["Luz": true, "Timbre": false]).disconnectionAlert(since: before))
        #expect(alert.title == "Timbre no comunica con el wifi")
        // Ni se repite mientras siga igual, ni se avisa cuando vuelve.
        #expect(home(["Luz": true, "Timbre": false]).disconnectionAlert(since: home(["Luz": true, "Timbre": false])) == nil)
        #expect(before.disconnectionAlert(since: home(["Luz": true, "Timbre": false])) == nil)
        // Un aparato recién añadido que ya estaba apagado no es una desconexión.
        #expect(home(["Luz": true, "Timbre": false]).disconnectionAlert(since: []) == nil)
    }

    @Test func severalAtOnceTravelInASingleAlert() throws {
        let before = home(["Aire": true, "Luz": true, "Timbre": true])
        let two = try #require(home(["Aire": false, "Luz": true, "Timbre": false]).disconnectionAlert(since: before))
        #expect(two.title == "2 aparatos no comunican con el wifi")
        #expect(two.body == "Aire, Timbre")
        let all = try #require(home(["Aire": false, "Luz": false, "Timbre": false]).disconnectionAlert(since: before))
        #expect(all.title == "Casa se ha quedado sin conexión")
    }

    @Test func aMutedDeviceIsNotAnnounced() {
        var after = home(["Luz": false, "Timbre": true])
        after[0].wantsConnectionAlerts = false
        #expect(after.disconnectionAlert(since: home(["Luz": true, "Timbre": true])) == nil)
        #expect(!Device(type: .iPad, name: "iPad").wantsConnectionAlerts)
    }
}
