import Foundation
import Testing
@testable import Dock

struct CorosFirmwareServiceTests {
    @Test func buildsTheUpdateFromTheArticle() async throws {
        let http = StubHTTPClient("<h3>November 2, 2026 - V3.2108.0</h3><ul><li>Turkish language.</li></ul>")
        let url = try #require(CorosModel.pace3.releaseNotesURL)
        let update = try await CorosFirmwareService(http: http).latestFirmware(at: url)

        #expect(http.requestedURLs == [url])
        #expect(update.latestVersion == "3.2108.0")
        #expect(update.highlights == ["Turkish language."])
        #expect(update.notesURL == url)
    }

    @Test func reportsArticlesWithoutFirmware() async throws {
        let service = CorosFirmwareService(http: StubHTTPClient("<p>Artículo de ayuda</p>"))
        let url = try #require(CorosModel.pace3.releaseNotesURL)
        await #expect(throws: ServiceError.noFirmwareInNotes) { try await service.latestFirmware(at: url) }
    }

    @Test func everyModelHasItsOwnArticle() {
        let urls = CorosModel.allCases.compactMap(\.releaseNotesURL)
        #expect(Set(urls).count == CorosModel.allCases.count)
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
