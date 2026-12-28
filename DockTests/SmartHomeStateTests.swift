import Foundation
import Testing
@testable import Dock

struct SmartHomeStateTests {
    private func device(
        _ kind: SmartHomeState.Kind, values: [String: JSONValue], properties: [TuyaProperty] = []
    ) -> SmartHomeState {
        SmartHomeState(
            tuyaID: "1", category: "", kind: kind, isOnline: true, values: values, properties: properties
        )
    }

    @Test(arguments: [
        ("dj", "luz comedor", SmartHomeState.Kind.light),
        ("kt", "aire dormitorio", .airConditioner),
        ("wxml", "receptor", .doorbell),
        ("qt", "Timbre cancela", .doorbell),
        ("cz", "Enchufe TV", .other)
    ])
    func kindComesFromTheCategoryOrTheName(category: String, name: String, kind: SmartHomeState.Kind) {
        #expect(SmartHomeState.Kind(category: category, name: name) == kind)
    }

    // MARK: Luces

    private var whiteLight: SmartHomeState {
        device(.light, values: [
            "switch_led": .bool(true), "work_mode": .text("white"), "bright_value_v2": .number(505),
            "colour_data_v2": .text(#"{"h":240,"s":1000,"v":500}"#)
        ], properties: [TuyaProperty(code: "bright_value_v2", minimum: 10, maximum: 1000)])
    }

    @Test func whiteLightReportsItsBrightness() throws {
        #expect(whiteLight.isOn == true)
        #expect(whiteLight.color == nil)
        #expect(whiteLight.supportsColor)
        #expect(try #require(whiteLight.brightness) == 0.5)
        #expect(whiteLight.settingBrightness(1) == ["bright_value_v2": .number(1000)])
        // Nunca se apaga bajando el brillo: para eso está el interruptor.
        #expect(whiteLight.settingBrightness(0) == ["bright_value_v2": .number(20)])
        #expect(whiteLight.turning(on: false) == ["switch_led": .bool(false)])
    }

    @Test func choosingAColorChangesTheMode() throws {
        let command = try #require(whiteLight.setting(LightColor(hue: 120, saturation: 1, brightness: 0.5)))
        #expect(command["work_mode"] == .text("colour"))
        // El aparato da el color como texto, así que se le manda igual.
        #expect(command["colour_data_v2"] == .text(#"{"h":120,"s":1000,"v":500}"#))

        let green = whiteLight.applying(command)
        #expect(green.color == LightColor(hue: 120, saturation: 1, brightness: 0.5))
        #expect(green.settingBrightness(1)?["colour_data_v2"] == .text(#"{"h":120,"s":1000,"v":1000}"#))
        #expect(green.settingWhite()?["work_mode"] == .text("white"))
    }

    /// El mismo verde, tal como lo escribe cada bombilla.
    @Test(arguments: [
        (JSONValue.object(["h": .number(120), "s": .number(1000), "v": .number(500)]), LightColor.Format.object(maximum: 1000)),
        (.text(#"{"h":120,"s":1000,"v":500}"#), .text(maximum: 1000)),
        (.text("007803e801f4"), .hex)
    ])
    func colorsAreReadAndWrittenInTheFormatOfTheDevice(value: JSONValue, format: LightColor.Format) throws {
        let green = LightColor(hue: 120, saturation: 1, brightness: 0.5)
        #expect(LightColor(value, format: format) == green)
        #expect(green.value(in: format) == value)

        let bulb = device(.light, values: [
            "switch_led": .bool(true), "work_mode": .text("colour"), "colour_data_v2": value
        ])
        #expect(bulb.color == green)
        #expect(bulb.setting(green)?["colour_data_v2"] == value)
    }

    @Test func theOldestBulbsAlsoWantTheColorInRGB() throws {
        let green = LightColor(hue: 120, saturation: 1, brightness: 1)
        #expect(green.value(in: .legacyHex) == .text("00ff000078ffff"))
        #expect(LightColor(.text("00ff000078ffff"), format: .legacyHex) == green)
        #expect(LightColor(.text("no es un color"), format: .legacyHex) == nil)
        #expect(LightColor(.text(""), format: .hex) == nil)
    }

    @Test func aBulbThatHasNeverShownAColorAcceptsOne() throws {
        let bulb = device(.light, values: ["bright_value": .number(500), "colour_data": .text("")], properties: [
            TuyaProperty(code: "bright_value", type: "value", minimum: 10, maximum: 1000),
            TuyaProperty(code: "colour_data", type: "string")
        ])
        #expect(bulb.setting(LightColor(hue: 0, saturation: 1, brightness: 1))?["colour_data"] == .text("000003e803e8"))
    }

    @Test func theBrightnessTakesALightOutOfItsScene() {
        let scene = whiteLight.applying(["work_mode": .text("scene")])
        #expect(whiteLight.isWhite)
        #expect(!scene.isWhite)
        #expect(scene.color == nil)
        #expect(scene.settingBrightness(1) == ["work_mode": .text("white"), "bright_value_v2": .number(1000)])
    }

    @Test func aLightThatIsOffTurnsOnWithTheOrder() {
        let off = whiteLight.applying(["switch_led": .bool(false)])
        #expect(off.turnedOn(off.settingBrightness(1)) == ["switch_led": .bool(true), "bright_value_v2": .number(1000)])
        #expect(whiteLight.turnedOn(whiteLight.settingBrightness(1)) == ["bright_value_v2": .number(1000)])
        #expect(off.light == nil)
        #expect(whiteLight.light?.brightness == 0.5)
    }

    @Test func oldBulbsUseOtherLimits() throws {
        let old = device(.light, values: [
            "switch_led": .bool(false), "work_mode": .text("colour"), "bright_value": .number(255),
            "colour_data": .object(["h": .number(0), "s": .number(255), "v": .number(51)])
        ])
        #expect(old.isOn == false)
        #expect(old.color == LightColor(hue: 0, saturation: 1, brightness: 0.2))
        let command = try #require(old.settingBrightness(1))
        #expect(command["colour_data"]?["v"] == .number(255))
    }

    // MARK: Aires

    private var airConditioner: SmartHomeState {
        device(.airConditioner, values: [
            "switch": .bool(true), "mode": .text("cold"), "temp_set": .number(220), "temp_current": .number(26)
        ], properties: [
            TuyaProperty(code: "temp_set", minimum: 160, maximum: 310, scale: 1),
            TuyaProperty(code: "temp_current", isWritable: false, minimum: -20, maximum: 100),
            TuyaProperty(code: "mode", options: ["auto", "cold", "wet", "hot", "wind", "eco"])
        ])
    }

    @Test func airConditionerTemperaturesFollowTheirScale() {
        #expect(airConditioner.targetTemperature == 22)
        #expect(airConditioner.currentTemperature == 26)
        #expect(airConditioner.temperatureLimits == 16...31)
        #expect(airConditioner.settingTemperature(23) == ["temp_set": .number(230)])
        #expect(airConditioner.settingTemperature(50) == ["temp_set": .number(310)])
        #expect(airConditioner.temperatureStep == 1)
    }

    @Test func halfDegreesAreOfferedOnlyIfTheDeviceHasThem() {
        let property = TuyaProperty(code: "temp_set", minimum: 160, maximum: 300, step: 5, scale: 1)
        #expect(device(.airConditioner, values: ["temp_set": .number(225)], properties: [property]).temperatureStep == 0.5)
    }

    @Test func airConditionerModesUseTheWordsOfEachMaker() {
        #expect(airConditioner.climateMode == .cool)
        #expect(airConditioner.climateModes == [.cool, .heat, .auto, .fan, .dry])
        #expect(airConditioner.setting(.heat) == ["mode": .text("hot")])
        #expect(device(.airConditioner, values: ["mode": .text("cool")]).setting(.heat) == nil)
    }

    @Test func withoutItsModelTheScaleIsGuessed() {
        let unknown = device(.airConditioner, values: ["temp_set": .number(225)])
        #expect(unknown.targetTemperature == 22.5)
        #expect(unknown.settingTemperature(23) == ["temp_set": .number(230)])
        #expect(device(.airConditioner, values: ["temp_set": .number(21)]).targetTemperature == 21)
    }

    // MARK: Imagen

    @Test func theImageShowsWhetherItIsOnOrConnected() {
        #expect(whiteLight.artwork == .bulbOn)
        #expect(whiteLight.applying(["switch_led": .bool(false)]).artwork == .bulbOff)
        #expect(airConditioner.artwork == .airConditionerOn)
        var doorbell = device(.doorbell, values: [:])
        #expect(doorbell.artwork == .chimeOn)
        doorbell.isOnline = false
        #expect(doorbell.artwork == .chimeOff)
        var light = whiteLight
        light.isOnline = false
        #expect(light.artwork == .bulbOff)
    }

    // MARK: Otros

    @Test func doorbellHasNothingToSwitch() {
        let doorbell = device(.doorbell, values: ["doorbell_ringtone": .text("1")])
        #expect(doorbell.isOn == nil)
        #expect(doorbell.turning(on: true) == nil)
    }

    @Test func readOnlySwitchesAreNotOffered() {
        let sensor = device(
            .other, values: ["switch": .bool(true)], properties: [TuyaProperty(code: "switch", isWritable: false)]
        )
        #expect(sensor.isOn == nil)
    }
}
