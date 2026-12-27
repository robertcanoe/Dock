import Foundation
import Testing
@testable import Dock

struct BatteryFileTests {
    @Test(arguments: [
        ("87", 87),
        ("87\n86\n", 86),
        ("86.99999523162842", 87),
        ("79,6 %", 80),
        ("100\r\n\r\n  \n", 100),
        ("87 · 27/12/2026 20:20", 87)
    ])
    func levelComesFromTheLastLine(text: String, level: Int) {
        #expect(BatteryFile.level(in: text) == level)
    }

    @Test(arguments: ["", "\n", "sin datos", "250", "99999999999999999999999"])
    func anythingElseIsRejected(text: String) {
        #expect(BatteryFile.level(in: text) == nil)
    }
}
