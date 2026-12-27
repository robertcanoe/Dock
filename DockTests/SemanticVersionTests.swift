import Testing
@testable import Dock

struct SemanticVersionTests {
    @Test(arguments: [
        ("26.2", "26.10"),
        ("9.3.5", "26.0"),
        ("18.6.2", "18.7"),
        ("V3.1908.0", "V3.2108.0"),
        ("2.82", "V 3.0808.0"),
        ("26.3", "26.3.1")
    ])
    func ordersNumericallyInsteadOfAlphabetically(older: String, newer: String) throws {
        let older = try #require(SemanticVersion(older))
        let newer = try #require(SemanticVersion(newer))
        #expect(older < newer)
        #expect(!(newer < older))
    }

    @Test(arguments: [
        ("26", "26.0.0"),
        ("iPadOS 18.6", "18.6"),
        ("V 3.0808.0", "3.808"),
        ("  v3.1908.0 ", "V3.1908.0")
    ])
    func ignoresDecorationAndTrailingZeros(lhs: String, rhs: String) throws {
        let lhs = try #require(SemanticVersion(lhs))
        let rhs = try #require(SemanticVersion(rhs))
        #expect(lhs == rhs)
        #expect(lhs.hashValue == rhs.hashValue)
    }

    @Test func picksTheVersionAndNotTheModelNumber() {
        #expect(SemanticVersion("COROS PACE 3 V3.1908.0")?.components == [3, 1908])
    }

    @Test func returnsNilWithoutDigits() {
        #expect(SemanticVersion("") == nil)
        #expect(SemanticVersion("última") == nil)
    }
}
