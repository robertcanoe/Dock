import Foundation
import Testing
@testable import Dock

struct TuyaCloudServiceTests {
    private static let list = #"""
    {"success": true, "t": 1798400000000, "result": {"total": 2, "devices": [
        {"device_id": "bf01", "name": "luz comedor", "category": "dj", "category_name": "Light", "online": true},
        {"device_id": "bf02", "name": "aire dormitorio", "category": "kt", "category_name": "AC", "online": false}
    ]}}
    """#
    private static let lightDetail = #"""
    {"success": true, "result": {"device_id": "bf01", "name": "luz comedor", "online": true,
        "properties": {"switch_led": true, "bright_value_v2": 1000, "work_mode": "white"}}}
    """#
    private static let climateDetail = #"""
    {"success": true, "result": {"device_id": "bf02", "online": true, "firmware_version": "1.0.0",
        "firmware_update_available": true, "properties": {"switch": false, "temp_set": 24, "mode": "cold"}}}
    """#
    private static let model = #"""
    {"success": true, "result": {"model": "{\"services\":[{\"properties\":[{\"code\":\"temp_set\",\"accessMode\":\"rw\",\"typeSpec\":{\"type\":\"value\",\"min\":16,\"max\":31,\"scale\":0}},{\"code\":\"mode\",\"accessMode\":\"rw\",\"typeSpec\":{\"type\":\"enum\",\"range\":[\"cold\",\"hot\"]}},{\"code\":\"temp_current\",\"accessMode\":\"ro\",\"typeSpec\":{\"type\":\"value\"}}]}]}"}}
    """#

    private func service(_ http: StubHTTPClient, key: String? = "sk-EU123") -> TuyaCloudService {
        TuyaCloudService(http: http) { key }
    }

    @Test func devicesComeWithTheirStateAndCapabilities() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("devices/all", Self.list), ("bf01/detail", Self.lightDetail), ("bf02/detail", Self.climateDetail),
            ("/model", Self.model)
        ])
        let devices = try await service(http).devices(known: [])

        #expect(devices.map(\.name) == ["luz comedor", "aire dormitorio"])
        #expect(devices.map(\.state.kind) == [.light, .airConditioner])
        #expect(devices[0].state.isOn == true)
        #expect(devices[0].state.brightness == 1)
        let climate = devices[1].state
        #expect(climate.isOnline)
        #expect(climate.isOn == false)
        #expect(climate.targetTemperature == 24)
        #expect(climate.temperatureLimits == 16...31)
        #expect(climate.climateModes == [.cool, .heat])
        #expect(climate.hasFirmwareUpdate)
        #expect(climate.lastOnline != nil)
        #expect(!devices[0].state.hasFirmwareUpdate)
        #expect(http.requests.allSatisfy { $0.headers["Authorization"] == "Bearer sk-EU123" })
        #expect(http.requests.allSatisfy { $0.url.host() == "openapi.tuyaeu.com" })
    }

    @Test func knownDevicesDoNotAskForTheirModelAgain() async throws {
        let http = StubHTTPClient(.failure(.offline), answers: [
            ("devices/all", Self.list), ("bf01/detail", Self.lightDetail), ("bf02/detail", Self.climateDetail),
            ("/model", Self.model)
        ])
        let first = try await service(http).devices(known: [])
        let modelRequests = { http.requestedURLs.count { $0.path().hasSuffix("/model") } }
        #expect(modelRequests() == 2)
        _ = try await service(http).devices(known: first.map(\.state))
        #expect(modelRequests() == 2)
    }

    @Test func aDeviceThatFailsKeepsWhatWasKnown() async throws {
        let known = SmartHomeState(
            tuyaID: "bf01", category: "dj", kind: .light, isOnline: true, values: ["switch_led": .bool(true)],
            properties: [TuyaProperty(code: "switch_led")]
        )
        let http = StubHTTPClient(.failure(.timedOut), answers: [("devices/all", Self.list)])
        let devices = try await service(http).devices(known: [known])
        #expect(devices.count == 2)
        #expect(devices[0].state.isOn == true)
    }

    @Test func aDeviceThatLeftTheAccountIsReported() async {
        let http = StubHTTPClient(#"{"success": true, "result": null}"#)
        let gone = SmartHomeState(tuyaID: "bf01", category: "dj", kind: .light, isOnline: true)
        await #expect(throws: SmartHomeError.deviceNotFound) { try await service(http).refreshed(gone) }
    }

    /// Ejemplo de la documentación de Tuya: el brillo va de 10 a 1000 aunque su código no acabe en `_v2`.
    @Test func theModelSaysTheLimitsOfEachProperty() throws {
        let json = #"""
        {"model": "{\"services\":[{\"properties\":[{\"code\":\"switch_led\",\"accessMode\":\"rw\",\"typeSpec\":{\"type\":\"bool\"}},{\"code\":\"bright_value\",\"accessMode\":\"rw\",\"typeSpec\":{\"type\":\"value\",\"min\":10,\"max\":1000,\"step\":1}}]}]}"}
        """#
        let model = try JSONDecoder().decode(TuyaValue.self, from: Data(json.utf8))
        var light = SmartHomeState(tuyaID: "1", category: "dj", kind: .light, isOnline: true)
        light.values = ["switch_led": .bool(true), "bright_value": .number(100)]
        light.properties = TuyaCloudService.properties(inModel: model)
        #expect(light.properties.map(\.code) == ["switch_led", "bright_value"])
        #expect(light.settingBrightness(1) == ["bright_value": .number(1000)])
        #expect(!light.supportsColor)
    }

    @Test func commandsTravelAsTextInsideTheJSON() async throws {
        let http = StubHTTPClient(#"{"success": true, "result": true}"#)
        let device = SmartHomeState(tuyaID: "bf01", category: "dj", kind: .light, isOnline: true)
        try await service(http).send(["switch_led": .bool(true), "bright_value_v2": .number(500)], to: device)

        let request = try #require(http.requests.first)
        #expect(request.method == "POST")
        #expect(request.url.path() == "/v1.0/end-user/devices/bf01/shadow/properties/issue")
        let body = try #require(request.body.map { String(decoding: $0, as: UTF8.self) })
        #expect(body == #"{"properties":"{\"bright_value_v2\":500,\"switch_led\":true}"}"#)
    }

    @Test(arguments: [
        ("sk-EUabc", "openapi.tuyaeu.com"), ("sk-WEabc", "openapi-weaz.tuyaeu.com"), ("sk-AZabc", "openapi.tuyaus.com")
    ])
    func theKeySaysWhichServerToUse(key: String, host: String) {
        #expect(TuyaCloudService.server(for: key)?.host() == host)
    }

    @Test(arguments: [
        (#"{"success": false, "code": 1010, "msg": "token invalid"}"#, 200, SmartHomeError.rejectedKey),
        (#"{"success": false, "code": 40000901, "msg": "device not exist"}"#, 200, .deviceNotFound),
        (#"{"success": false, "code": 1108, "msg": "uri path invalid"}"#, 200, .refused(code: 1108, message: "uri path invalid")),
        ("", 401, .rejectedKey),
        ("Too many requests", 429, .tooManyRequests)
    ])
    func failuresAreExplained(json: String, status: Int, error: SmartHomeError) async {
        await #expect(throws: error) { try await service(StubHTTPClient(json, status: status)).devices(known: []) }
    }

    @Test func nothingIsSentWithoutAValidKey() async {
        let http = StubHTTPClient(Self.list)
        await #expect(throws: SmartHomeError.missingKey) { try await service(http, key: nil).devices(known: []) }
        await #expect(throws: SmartHomeError.malformedKey) { try await service(http, key: "hola").devices(known: []) }
        #expect(http.requests.isEmpty)
    }
}
