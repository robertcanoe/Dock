import Foundation
import Testing
@testable import Dock

struct CorosFirmwareServiceTests {
    /// Principio de la respuesta real de la API para el PACE 3, del 27 de diciembre de 2026.
    private let response = #"""
    {
      "article": {
        "id": 20087694119828,
        "html_url": "https://support.coros.com/hc/en-us/articles/20087694119828-COROS-PACE-3-Release-Notes",
        "name": "COROS PACE 3 Release Notes",
        "locale": "en-us",
        "edited_at": "2026-11-30T19:58:14Z",
        "body": "<h3 id=\"h_01M3527VZV23CSG5HVYMTAQ8ZS\">November 25, 2026 - <span style=\"color: #C72809;\">V3.2208.0</span>\n</h3><ul>\n<li data-list-item-id=\"e9e407875c211ed6187d2206b23643076\">Running Efficiency Score: Algorithm optimizations to more accurately reflect your condition on each run.</li>\n<li data-list-item-id=\"e0f6cb86a570a9e6e09a1f27d67ae63d8\">Voice Alerts: Now available in German and Spanish during your activities.</li>\n<li data-list-item-id=\"e2e618625e016a46d38dcf873bd2026db\">Other performance enhancements and bug fixes</li>\n</ul><h3 id=\"h_01M8Q0JNE1YZV55EA7MHP9XXF5\">November 2, 2026 - <span style=\"color: #C72809;\">V3.2108.0</span>\n</h3><ul>\n<li data-list-item-id=\"e9e7f7e5c49a87abbb862c6a5d20ecb76\">Turkish language is now available on your device.</li>\n<li data-list-item-id=\"e3578570394e169b205181d93ed68c5fb\">Additional bug fixes and performance optimizations.</li>\n</ul>"
      }
    }
    """#

    @Test func readsTheOfficialArticle() async throws {
        let http = StubHTTPClient(response)
        let url = try #require(CorosModel.pace3.releaseNotesURL)
        let update = try await CorosFirmwareService(http: http).latestFirmware(at: url)

        #expect(http.requestedURLs.map(\.absoluteString) == [
            "https://support.coros.com/api/v2/help_center/en-us/articles/20087694119828.json"
        ])
        #expect(update.latestVersion == "3.2208.0")
        #expect(update.releaseDate == Date(timeIntervalSince1970: 1_795_608_000))
        #expect(update.highlights == [
            "Running Efficiency Score: Algorithm optimizations to more accurately reflect your condition on each run.",
            "Voice Alerts: Now available in German and Spanish during your activities.",
            "Other performance enhancements and bug fixes"
        ])
        // El enlace que se enseña es el de la web, no el de la API.
        #expect(update.notesURL == url)
    }

    @Test(arguments: [
        ("https://support.coros.com/hc/en-us/articles/20087694119828-COROS-PACE-3-Release-Notes", "20087694119828"),
        ("https://support.coros.com/hc/es/articles/123", "123"),
        ("https://support.coros.com/hc/en-us/sections/20082056631700", nil),
        ("https://coros.com/articles/123", nil)
    ] as [(String, String?)])
    func recognisesHelpCenterArticles(address: String, id: String?) throws {
        let api = CorosFirmwareService.articleAPI(for: try #require(URL(string: address)))
        #expect(api?.absoluteString == id.map { "https://support.coros.com/api/v2/help_center/en-us/articles/\($0).json" })
    }

    @Test func otherPagesAreReadDirectly() async throws {
        let http = StubHTTPClient("<h3>November 2, 2026 - V3.2108.0</h3><ul><li>Turkish language.</li></ul>")
        let url = try #require(URL(string: "https://coros.com/firmware"))
        let update = try await CorosFirmwareService(http: http).latestFirmware(at: url)
        #expect(http.requestedURLs == [url])
        #expect(update.latestVersion == "3.2108.0")
    }

    @Test func reportsArticlesItCannotUse() async throws {
        let url = try #require(CorosModel.pace3.releaseNotesURL)
        let help = CorosFirmwareService(http: StubHTTPClient(#"{ "article": { "body": "<p>Ayuda</p>" } }"#))
        await #expect(throws: ServiceError.noFirmwareInNotes) { try await help.latestFirmware(at: url) }

        let page = CorosFirmwareService(http: StubHTTPClient("<html></html>"))
        await #expect(throws: ServiceError.unexpectedFormat) { try await page.latestFirmware(at: url) }
    }

    @Test func explainsThatCorosRefusedTheRequest() async throws {
        let service = CorosFirmwareService(http: StubHTTPClient(.failure(.http(403))))
        let url = try #require(CorosModel.pace3.releaseNotesURL)
        await #expect(throws: ServiceError.corosRefused) { try await service.latestFirmware(at: url) }
    }

    @Test func modelsDoNotShareArticles() {
        let urls = CorosModel.allCases.compactMap(\.releaseNotesURL)
        #expect(Set(urls).count == urls.count)
        #expect(CorosModel.allCases.filter { $0.releaseNotesURL == nil } == [.vertix4])
    }

    @Test func aModelWithoutArticleWaitsForItsAddress() {
        var device = Device(type: .corosWatch, name: "Reloj", installedVersion: "3.2208.0")
        device.coros = CorosConfiguration(model: .vertix4)
        #expect(device.updateStatus == .notConfigured)
        device.coros?.customNotesURL = "https://support.coros.com/hc/en-us/articles/1"
        #expect(device.updateStatus == .unknown)
    }

    @Test func customArticleTakesPriorityAndMustBeFromCoros() {
        var configuration = CorosConfiguration(model: .pace3)
        #expect(configuration.releaseNotesURL == CorosModel.pace3.releaseNotesURL)

        configuration.customNotesURL = " https://support.coros.com/hc/en-us/articles/1 "
        #expect(configuration.releaseNotesURL?.absoluteString == "https://support.coros.com/hc/en-us/articles/1")

        for text in ["http://support.coros.com/a", "https://coros.com.example.org/a", "https://example.org", "coros"] {
            configuration.customNotesURL = text
            #expect(configuration.releaseNotesURL == nil)
        }
    }
}
