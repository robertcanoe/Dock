import Foundation
import Testing
@testable import Dock

struct CorosReleaseNotesParserTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    /// Página con la plantilla de Zendesk: cabecera y barra lateral con ruido alrededor del artículo.
    private func page(_ body: String) -> String {
        """
        <html><head><title>COROS PACE 3 Release Notes</title><script>var v = "V9.9999.0 - January 1, 2030";</script></head>
        <body><nav><a href="#">COROS App V4.30.0 - December 1, 2026</a></nav>
        <article class="article"><h1>COROS PACE 3 Release Notes</h1>
        <div class="article-body">\(body)</div>
        <div class="article-votes"><p>V8.0.0 - January 1, 2029</p></div></article></body></html>
        """
    }

    @Test func readsVersionDateAndHighlightsOfTheNewestEntry() throws {
        let html = page("""
        <h3><strong>November 2, 2026 - V3.2108.0</strong></h3>
        <ul><li>Turkish language is now&nbsp;available on your device.</li>
            <li><p>Bug fixes &amp; performance optimizations.</p></li></ul>
        <h3><strong>September 26, 2026 - V3.2008.0</strong></h3>
        <ul><li>Passcode lock.</li></ul>
        """)
        let release = try #require(CorosReleaseNotesParser.latestRelease(in: html))
        #expect(release.version == "3.2108.0")
        #expect(release.date == day(2026, 11, 2))
        #expect(release.highlights == [
            "Turkish language is now available on your device.",
            "Bug fixes & performance optimizations."
        ])
    }

    @Test(arguments: [
        "<h2>V3.1908.0 (August 31, 2026)</h2>",
        "<h2>V 3.1908.0</h2><p>Release Date: August 31, 2026</p>",
        "<p><strong>August 31, 2026</strong></p><p><strong>V3.1908.0</strong></p>",
        "<p>COROS PACE 3 Firmware V3.1908.0 – Aug. 31st, 2026</p>",
        "<p>Version 3.1908.0<br>08/31/2026</p>"
    ])
    func toleratesDifferentHeadingLayouts(heading: String) throws {
        let release = try #require(CorosReleaseNotesParser.latestRelease(in: page(heading + "<ul><li>Climb Alerts.</li></ul>")))
        #expect(release.version == "3.1908.0")
        #expect(release.date == day(2026, 8, 31))
        #expect(release.highlights == ["Climb Alerts."])
    }

    @Test func comparesVersionsInsteadOfTrustingTheOrder() throws {
        let html = page("""
        <h3>December 20, 2022 - V2.82</h3><h3>August 19, 2025 - V 3.0808.0</h3>
        <h3>June 23, 2026 - V3.1708.0</h3><h3>March 31, 2026 - V3.1508.0</h3>
        """)
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.version == "3.1708.0")
    }

    @Test func ignoresAppVersionsMentionedInTheText() {
        let html = page("""
        <p>Update the COROS app to V4.30.0 or later (December 1, 2026) before installing this firmware.</p>
        <h3>November 2, 2026 - V3.2108.0</h3>
        <ul><li>Requires COROS app V4.28.0, published October 30, 2026.</li></ul>
        """)
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.version == "3.2108.0")
    }

    @Test(arguments: [
        "<p><a>November 2, 2026 - V3.2108.0</a></p><p><a>September 26, 2026 - V3.2008.0</a></p>",
        "<ul><li><a>November 2, 2026 - V3.2108.0</a></li><li><a>September 26, 2026 - V3.2008.0</a></li></ul>"
    ])
    func skipsTheTableOfContents(contents: String) {
        let html = page(contents + """
        <h3>November 2, 2026 - V3.2108.0</h3><ul><li>Turkish language.</li></ul>
        <h3>September 26, 2026 - V3.2008.0</h3><ul><li>Passcode lock.</li></ul>
        """)
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.highlights == ["Turkish language."])
    }

    @Test func acceptsEntriesWrittenAsAList() {
        let html = page("<ul><li>November 2, 2026 - V3.2108.0</li><li>September 26, 2026 - V3.2008.0</li></ul>")
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.version == "3.2108.0")
    }

    @Test func betasAreNotOfferedAsUpdates() {
        let html = page("<h3>December 1, 2026 - V3.2308.0 (Beta)</h3><h3>November 2, 2026 - V3.2108.0</h3>")
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.version == "3.2108.0")
    }

    @Test func usesParagraphsWhenThereAreNoLists() {
        let html = page("<h3>May 15, 2026 - V3.1608.0</h3><p>Voice Control.</p><p>Auto Lap options.</p>")
        #expect(CorosReleaseNotesParser.latestRelease(in: html)?.highlights == ["Voice Control.", "Auto Lap options."])
    }

    @Test func limitsTheSummary() throws {
        let items = (1...20).map { "<li>Cambio \($0) \(String(repeating: "x", count: 300))</li>" }.joined()
        let release = try #require(CorosReleaseNotesParser.latestRelease(in: page("<h3>May 15, 2026 - V3.1608.0</h3><ul>\(items)</ul>")))
        #expect(release.highlights.count == CorosReleaseNotesParser.maxHighlights)
        #expect(release.highlights.allSatisfy { $0.count <= 181 })
    }

    @Test(arguments: ["", "<html></html>", "<p>COROS PACE 3</p>", "<p>V3.1908.0 sin fecha en ningún sitio</p>"])
    func returnsNilWithoutReleases(html: String) {
        #expect(CorosReleaseNotesParser.latestRelease(in: html) == nil)
    }

    @Test func impossibleDatesAreRejected() {
        #expect(CorosReleaseNotesParser.date(in: "February 31, 2026") == nil)
        #expect(CorosReleaseNotesParser.date(in: "13/45/2026") == nil)
    }
}
