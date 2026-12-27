import Foundation
import Testing
@testable import Dock

struct AppleUpdateServiceTests {
    /// Recorte de una respuesta real de ipsw.me, del 27 de diciembre de 2026.
    private let response = """
    {
      "name": "iPhone 15 Pro",
      "identifier": "iPhone16,1",
      "boards": [{ "boardconfig": "D83AP", "platform": "", "cpid": 33072, "bdid": 4 }],
      "boardconfig": "D83AP", "platform": "", "cpid": 33072, "bdid": 4,
      "firmwares": [
        { "identifier": "iPhone16,1", "version": "27.3.1", "buildid": "24C101",
          "sha1sum": "1c00db951cb50ffdba4fbfbe3ddc6afd1a7dfe42", "filesize": 12772816178,
          "url": "https://updates.cdn-apple.com/2026FallFCS/iPhone16,1_27.3.1_24C101_Restore.ipsw",
          "releasedate": "2026-12-21T18:50:49Z", "uploaddate": "2026-12-19T18:11:45Z", "signed": true },
        { "identifier": "iPhone16,1", "version": "27.3", "buildid": "24C69", "filesize": 1,
          "url": "https://updates.cdn-apple.com/2026FallFCS/iPhone16,1_27.3_24C69_Restore.ipsw",
          "releasedate": "2026-12-14T18:21:00Z", "uploaddate": "2026-12-11T00:00:00Z", "signed": true }
      ]
    }
    """

    @Test func picksTheHighestSignedVersion() throws {
        let release = try AppleUpdateService.parse(Data(response.utf8))
        #expect(release.modelName == "iPhone 15 Pro")
        #expect(release.update.latestVersion == "27.3.1")
        #expect(release.update.build == "24C101")
        #expect(release.update.releaseDate == Date(timeIntervalSince1970: 1_797_879_049))
        #expect(release.update.notesURL?.absoluteString == "https://support.apple.com/149076")
    }

    @Test func comparesVersionsNumericallyAndSkipsUnsignedOnes() throws {
        let json = """
        { "name": "iPhone", "identifier": "iPhone16,1", "firmwares": [
          { "version": "27.4", "buildid": "sin firmar", "releasedate": "2027-01-10T18:00:00Z", "signed": false },
          { "version": "26.9", "buildid": "a", "releasedate": "2026-12-22T18:00:00Z", "signed": true },
          { "version": "26.10", "buildid": "b", "releasedate": null, "signed": true }
        ] }
        """
        #expect(try AppleUpdateService.parse(Data(json.utf8)).update.latestVersion == "26.10")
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

    @Test func recognisesTheAnswerForAnUnknownModel() async {
        // Es lo que contesta ipsw.me, con código 200.
        let service = AppleUpdateService(http: StubHTTPClient("An error occurred."))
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
