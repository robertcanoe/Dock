import Foundation
import Testing
@testable import Dock

struct AppleUpdateServiceTests {
    /// Recorte de una respuesta real de ipsw.me con los campos que usa la app y alguno más.
    private let response = """
    {
      "name": "iPhone 15 Pro",
      "identifier": "iPhone16,1",
      "boardconfig": "D83AP",
      "platform": "t8130",
      "cpid": 33072,
      "firmwares": [
        { "identifier": "iPhone16,1", "version": "27.4", "buildid": "24E100", "filesize": 9,
          "url": "https://updates.cdn-apple.com/a.ipsw", "releasedate": "2026-12-28T18:00:00Z", "signed": false },
        { "identifier": "iPhone16,1", "version": "26.10", "buildid": "23K10", "filesize": 9,
          "url": "https://updates.cdn-apple.com/b.ipsw", "releasedate": "2026-12-21T18:00:00Z", "signed": true },
        { "identifier": "iPhone16,1", "version": "27.3.1", "buildid": "24D81", "filesize": 9,
          "url": "https://updates.cdn-apple.com/c.ipsw", "releasedate": "2026-12-21T18:00:00Z", "signed": true },
        { "identifier": "iPhone16,1", "version": "27.3", "buildid": "24D60", "filesize": 9,
          "url": "https://updates.cdn-apple.com/d.ipsw", "releasedate": null, "signed": true }
      ]
    }
    """

    @Test func picksTheHighestSignedVersion() throws {
        let release = try AppleUpdateService.parse(Data(response.utf8))
        #expect(release.modelName == "iPhone 15 Pro")
        #expect(release.update.latestVersion == "27.3.1")
        #expect(release.update.build == "24D81")
        #expect(release.update.releaseDate == Date(timeIntervalSince1970: 1_797_876_000))
        #expect(release.update.notesURL?.absoluteString == "https://support.apple.com/149076")
    }

    @Test func sameVersionIsResolvedByReleaseDate() throws {
        let json = """
        { "name": "iPad", "identifier": "iPad14,5", "firmwares": [
          { "version": "27.3", "buildid": "nueva", "releasedate": "2026-12-02T18:00:00Z", "signed": true },
          { "version": "27.3", "buildid": "vieja", "releasedate": "2026-12-01T18:00:00Z", "signed": true }
        ] }
        """
        #expect(try AppleUpdateService.parse(Data(json.utf8)).update.build == "nueva")
    }

    @Test func rejectsResponsesItCannotUse() {
        #expect(throws: ServiceError.unexpectedFormat) {
            try AppleUpdateService.parse(Data("<html></html>".utf8))
        }
        let unsigned = #"{ "name": "iPad", "identifier": "iPad7,5", "firmwares": [] }"#
        #expect(throws: ServiceError.noSignedFirmware) {
            try AppleUpdateService.parse(Data(unsigned.utf8))
        }
    }

    @Test func asksForTheRightDevice() async throws {
        let http = StubHTTPClient(response)
        _ = try await AppleUpdateService(http: http).latestRelease(for: "iPhone16,1")
        #expect(http.requestedURLs.map(\.absoluteString) == ["https://api.ipsw.me/v4/device/iPhone16,1?type=ipsw"])
    }

    @Test(arguments: ["", "iPad", "iPad 14,5", "../devices", "iPad14,5?x=1"])
    func malformedIdentifiersNeverReachTheNetwork(identifier: String) async {
        let http = StubHTTPClient(response)
        await #expect(throws: ServiceError.unknownModel(identifier)) {
            try await AppleUpdateService(http: http).latestRelease(for: identifier)
        }
        #expect(http.requestedURLs.isEmpty)
    }

    @Test func notFoundMeansUnknownModel() async {
        let service = AppleUpdateService(http: StubHTTPClient(.failure(.http(404))))
        await #expect(throws: ServiceError.unknownModel("iPad99,9")) {
            try await service.latestRelease(for: "iPad99,9")
        }
    }

    @Test(arguments: [
        ("iPad14,5", "26.7.4", "https://support.apple.com/123074"),
        ("iPhone12,1", "18.7.12", "https://support.apple.com/121161"),
        ("iPhone16,1", "31.0", "https://support.apple.com/100100")
    ])
    func linksToTheReleaseNotesOfEachMajorVersion(identifier: String, version: String, url: String) {
        #expect(AppleReleaseNotes.url(identifier: identifier, version: version)?.absoluteString == url)
    }

    @Test func catalogIdentifiersAreValidAndUnique() {
        let identifiers = AppleModelCatalog.iPads.flatMap(\.models).map(\.identifier)
        #expect(Set(identifiers).count == identifiers.count)
        #expect(identifiers.allSatisfy { AppleUpdateService.endpoint(for: $0) != nil })
        #expect(AppleModelCatalog.iPadName(for: "iPad14,5") == "iPad Pro 12,9\" (6.ª gen.)")
    }
}
