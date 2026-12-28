import Foundation
import Network
import Testing
import UIKit
@testable import Dock

/// Comprobaciones que necesitan iOS: símbolos del sistema, `Info.plist` y servicios reales.
struct PlatformTests {
    /// Lee los nombres de símbolo del propio código fuente, así que un símbolo mal escrito se
    /// detecta aunque nadie abra la pantalla donde se usa.
    @Test(.enabled(if: FileManager.default.fileExists(atPath: PlatformTests.sources.path())))
    func everySFSymbolExists() throws {
        let files = try #require(FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil))
        var symbols: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            for line in code.split(separator: "\n") where line.contains(/system(Name|Image)|symbolName|case |default:|return "/) {
                symbols.formUnion(line.matches(of: /"([a-z0-9]+(?:\.[a-z0-9]+)*)"/).map { String($0.output.1) })
            }
        }
        // «2.1» no es un símbolo, sino una propiedad del robot.
        symbols = symbols.filter { $0.contains(where: \.isLetter) }
        let missing = symbols.filter { UIImage(systemName: $0) == nil }
        #expect(symbols.count > 30)
        #expect(missing.isEmpty, "No existen: \(missing.sorted().joined(separator: ", "))")
    }

    private static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appending(path: "Dock")

    /// La app enlaza páginas del repositorio: si se mueve una, el enlace se rompería sin que nadie lo viera.
    @Test(.enabled(if: FileManager.default.fileExists(atPath: PlatformTests.sources.path())))
    func everyLinkedPageExists() throws {
        let files = try #require(FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil))
        let repository = Self.sources.deletingLastPathComponent()
        var pages: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            pages.formUnion(code.matches(of: /DocumentationLink\([^)]*page: "([^"]+)"/).map { String($0.output.1) })
        }
        #expect(pages.count == 4)
        for page in pages {
            #expect(FileManager.default.fileExists(atPath: repository.appending(path: page).path()), "Falta \(page)")
        }
    }

    @Test func everyDeviceImageIsInTheCatalog() {
        for artwork in DeviceArtwork.allCases {
            #expect(UIImage(named: artwork.assetName) != nil, "Falta \(artwork.assetName)")
        }
    }

    /// iOS fija el color de la app la primera vez que algo lo consulta. Si ocurre demasiado pronto al
    /// arrancar, se queda con el azul estándar.
    @MainActor
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func controlsUseTheAccentColorOfTheApp(style: UIUserInterfaceStyle) throws {
        let traits = UITraitCollection(userInterfaceStyle: style)
        func components(_ color: UIColor) -> [CGFloat] {
            var (red, green, blue) = (CGFloat.zero, CGFloat.zero, CGFloat.zero)
            color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: nil)
            return [red, green, blue].map { ($0 * 255).rounded() }
        }
        let accent = try #require(UIColor(named: "AccentColor"))
        #expect(components(.tintColor) == components(accent))
    }

    @Test func infoPlistExplainsEveryPermission() throws {
        let info = try #require(Bundle.main.infoDictionary)
        for key in ["NSBluetoothAlwaysUsageDescription", "NSLocalNetworkUsageDescription"] {
            let text = try #require(info[key] as? String)
            #expect(text.count > 20)
        }
        // Sin declararla, pedir una tarea en segundo plano cierra la app.
        #expect(info["BGTaskSchedulerPermittedIdentifiers"] as? [String] == [UpdateSchedule.taskIdentifier])
        #expect(info["UIBackgroundModes"] as? [String] == ["fetch"])
        // iOS no deja buscar un tipo de servicio que no esté declarado, y falla en silencio.
        #expect(Set(info["NSBonjourServices"] as? [String] ?? []) == Set(BonjourBrowser.types.map(\.type)))
    }

    @Test(arguments: [
        (0b1000_0000_0000_0000_0000 | 27, 25, 27),  // el resto de los bits son indicadores
        (22, 25, 22),                               // `UIDevice` todavía no se ha enterado
        (100, 100, 100),
        (0, 25, nil),                               // sin publicar
        (80, 25, nil),
        (255, 100, nil)
    ] as [(UInt64, Int, Int?)])
    func exactBatteryLevelHasToMatchTheRoundedOne(state: UInt64, rounded: Int, level: Int?) {
        #expect(SystemBatteryLevel.level(state: state, near: rounded) == level)
    }

    /// El llavero de verdad, con un servicio aparte para no tocar la clave del usuario.
    @Test func keychainKeepsASecretUntilItIsDeleted() throws {
        let keychain = KeychainService(service: "com.robertcanoe.Dock.tests")
        try keychain.save("primera", as: "clave")
        try keychain.save("segunda", as: "clave")
        #expect(keychain.read("clave") == "segunda")
        #expect(keychain.read("otra") == nil)
        try keychain.save(nil, as: "clave")
        #expect(keychain.read("clave") == nil)
    }

    @MainActor
    @Test func localDeviceReportsItsModelAndVersion() {
        let snapshot = LocalDeviceService().snapshot()
        #expect(snapshot.systemVersion == UIDevice.current.systemVersion)
        #expect(AppleUpdateService.endpoint(for: snapshot.modelIdentifier) != nil)
    }

    @MainActor
    @Test func hardwareNameIsReadFromTheSystem() {
        // Sin la variable del simulador se lee `utsname`, que en un Mac con Apple Silicon da «arm64».
        #expect(!LocalDeviceService.modelIdentifier(environment: [:]).isEmpty)
        #expect(LocalDeviceService.modelIdentifier(environment: ["SIMULATOR_MODEL_IDENTIFIER": "iPhone16,1"]) == "iPhone16,1")
    }

    #if targetEnvironment(simulator)
    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func findsAndResolvesAServiceOnTheLocalNetwork() async throws {
        let name = "Dock \(UUID().uuidString.prefix(8))"
        let listener = try NWListener(service: NWListener.Service(name: name, type: "_ssh._tcp"), using: .tcp)
        listener.newConnectionHandler = { $0.cancel() }
        listener.start(queue: .global())
        defer { listener.cancel() }

        let browser = BonjourBrowser()
        browser.start()
        defer { browser.stop() }
        while !browser.hosts.contains(where: { $0.name == name }) { try await Task.sleep(for: .milliseconds(100)) }

        let host = try #require(browser.hosts.first { $0.name == name })
        #expect(host.services == [.ssh])
        let address = try #require(await browser.resolveAddress(of: host))
        #expect(address.hasSuffix(".local"))
    }

    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func bluetoothIsReportedAsUnavailableInTheSimulator() async throws {
        let service = CorosBLEService()
        #expect(service.status == .idle)

        service.startScan(includingAll: false)
        while service.status == .starting { try await Task.sleep(for: .milliseconds(50)) }
        #expect(service.status == .unsupported)
        #expect(!service.isScanning)
        #expect(service.nearby.isEmpty)
    }
    #endif
}
