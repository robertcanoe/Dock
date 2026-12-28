import Foundation
import Testing
@testable import Dock

struct StarlinkFormatTests {
    private let spanish = Locale(identifier: "es_ES")

    @Test(arguments: [
        (0.0, "0", "kb/s"), (490_000, "490", "kb/s"), (1_250_000, "1,2", "Mb/s"), (8_900_000, "8,9", "Mb/s"),
        (24_500_000, "24", "Mb/s"), (124_600_000, "125", "Mb/s"), (1_000_000_000, "1", "Gb/s"), (2.54e9, "2,5", "Gb/s")
    ])
    func speedsUseTheUnitThatReadsBest(bits: Double, value: String, unit: String) {
        let speed = bits.bitRate(locale: spanish)
        #expect(speed.value == value)
        #expect(speed.unit == unit)
    }

    @Test func amountsAreShort() {
        #expect(412.64.gigabytes(locale: spanish) == "412,6\u{00A0}GB")
        #expect(1250.0.gigabytes(locale: spanish) == "1,2\u{00A0}TB")
        #expect(0.0125.share(locale: spanish).hasPrefix("1,2"))
        #expect(0.0001.share(locale: spanish).hasPrefix("0"))
    }

    @Test func durationsKeepTheTwoLargestUnits() {
        let long = (9 * 86_400 + 4 * 3600 + 120.0).duration(locale: spanish)
        #expect(long.contains("9"))
        #expect(long.contains("4"))
        #expect(!long.contains("2"))
        #expect(3.2.duration(locale: spanish).hasPrefix("3"))
    }

    @Test(arguments: [
        (StarlinkStatus.Update.Phase.idle, "Al día"), (.fetching, "Descargando, 45"), (.writing, "Instalando, 45"),
        (.rebootRequired, "Se estrena a las 3:00"), (.disabled, "Desactivadas"), (.faulted, "Ha fallado")
    ])
    func updatesAreExplained(phase: StarlinkStatus.Update.Phase, title: String) {
        let update = StarlinkStatus.Update(phase: phase, progress: 0.45, rebootHour: 3)
        #expect(update.title(locale: spanish).hasPrefix(title))
    }

    @Test(arguments: [(-40.0, 1.0), (-50, 1), (-67.5, 0.5), (-90, 0.1)])
    func signalGoesFromZeroToOne(level: Double, strength: Double) {
        #expect(abs(level.signalStrength - strength) < 0.001)
    }

    /// El nombre es lo único que dice qué es cada aparato.
    @Test(arguments: [
        ("iPhone de Ana", "iphone"), ("iPad-mini", "ipad"), ("MacBook Pro", "laptopcomputer"), ("Tele Salón", "tv"),
        ("LG webOS TV", "tv"), ("PS5-123", "gamecontroller"), ("PC Casa", "desktopcomputer"), ("Conga", "circle.circle"),
        ("Apple Watch", "applewatch"), ("Aire Salón", "air.conditioner.horizontal"), ("Luz Habitación", "lightbulb"),
        ("Lámpara", "lightbulb"), ("Timbre Cancela", "bell"), ("EPSON1234", "printer"),
        // Parecidos que no lo son.
        ("Hpx-1", "dot.radiowaves.right"), ("ESP_4F21", "dot.radiowaves.right"), ("Sin nombre", "dot.radiowaves.right")
    ])
    func iconsComeFromTheName(name: String, icon: String) {
        #expect(StarlinkClient(id: "1", name: name, link: .band5).icon == icon)
    }

    @Test func unknownDevicesOnACableHaveTheirOwnIcon() {
        #expect(StarlinkClient(id: "1", name: "Sin nombre", link: .cable).icon == "cable.connector")
    }
}
