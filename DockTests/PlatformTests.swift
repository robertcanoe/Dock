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
        #expect(pages.count == 5)
        for page in pages {
            #expect(FileManager.default.fileExists(atPath: repository.appending(path: page).path()), "Falta \(page)")
        }
    }

    /// Estos salen de una tabla, así que la prueba de arriba no los ve.
    @Test func everyIconOfTheWifiExists() {
        let others = [StarlinkLink.cable, .band2].map { StarlinkClient(id: "", name: "", link: $0).icon }
        for icon in StarlinkClient.icons.map(\.icon) + others + ["wifi.router"] {
            #expect(UIImage(systemName: icon) != nil, "No existe \(icon)")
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

    /// La antena y su router solo hablan sin cifrar. iOS lo permite dentro de casa y en ningún sitio más.
    @Test(arguments: [
        ("http://192.168.100.1:9201", true), ("http://192.168.1.1:9001", true), ("http://example.com", false)
    ])
    func plainHTTPIsOnlyForTheDish(address: String, isAllowed: Bool) async throws {
        let request = URLRequest(url: try #require(URL(string: address)), timeoutInterval: 1)
        var code: URLError.Code?
        do { _ = try await URLSession.shared.data(for: request) } catch { code = (error as? URLError)?.code }
        #expect((code != .appTransportSecurityRequiresSecureConnection) == isAllowed)
    }

    /// La sesión de Starlink viaja como Dock la manda, sin que iOS le añada ni le quite cookies.
    @Test(.timeLimit(.minutes(1)))
    func cookiesAreInTheHandsOfTheService() async throws {
        let server = try await CannedServer(answer: """
        HTTP/1.1 200 OK\r
        Content-Length: 2\r
        Grpc-Status: 0\r
        Set-Cookie: Pase=nuevo; Path=/; HttpOnly; Expires=Fri, 01 Jan 2100 00:00:00 GMT\r
        Set-Cookie: Pase.C1=trozo; Path=/\r
        Set-Cookie: Vieja=; Path=/; Expires=Thu, 01 Jan 1970 00:00:00 GMT\r
        Connection: close\r
        \r
        ok
        """)
        let client = URLSessionHTTPClient()
        let url = try #require(URL(string: "http://127.0.0.1:\(server.port)/"))
        for _ in 0..<2 {
            let request = HTTPRequest(
                url: url, method: "POST", headers: ["Cookie": "Sesion=larga; Pase=viejo"], body: Data("hola".utf8), isLocal: true
            )
            let response = try await client.response(to: request)
            #expect(response.status == 200)
            #expect(response.data == Data("ok".utf8))
            #expect(response.headers["grpc-status"] == "0")
            #expect(response.cookies == ["Pase": "nuevo", "Pase.C1": "trozo", "Vieja": nil])
        }
        let cookies = server.requests.map { request in
            request.split(separator: "\r\n").filter { $0.lowercased().hasPrefix("cookie:") }.map(String.init)
        }
        #expect(cookies == [["Cookie: Sesion=larga; Pase=viejo"], ["Cookie: Sesion=larga; Pase=viejo"]])
    }

    /// Al entrar en la web de Starlink, la sesión se recoge del navegador, aunque la página no pueda verla.
    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func theSessionIsReadFromTheSignInPage() async throws {
        let server = try await CannedServer(answer: """
        HTTP/1.1 200 OK\r
        Content-Type: text/html\r
        Content-Length: 2\r
        Set-Cookie: Starlink.Com.Sso=larga; Path=/; HttpOnly; Expires=Fri, 01 Jan 2100 00:00:00 GMT\r
        Set-Cookie: Starlink.Com.Access.V1=corta; Path=/; HttpOnly\r
        Connection: close\r
        \r
        ok
        """)
        let page = try #require(StarlinkSignInPage(address: "http://127.0.0.1:\(server.port)/account"))
        var session: StarlinkSession?
        while session == nil {
            try await Task.sleep(for: .milliseconds(100))
            session = await page.session()
        }
        #expect(session?.cookies == ["Starlink.Com.Sso": "larga", "Starlink.Com.Access.V1": "corta"])
        // Lo que deje otro sitio en la misma página no se toca.
        let other = try #require(HTTPCookie(properties: [.name: "otra", .value: "1", .domain: "ejemplo.com", .path: "/"]))
        await page.webView.configuration.websiteDataStore.httpCookieStore.setCookie(other)
        #expect(await page.session() == session)
    }

    /// Como las manda Starlink: seguras, para todo su dominio, partidas en trozos y juntas en una sola cabecera.
    @Test func cookiesOfARealSiteAreUnderstood() throws {
        let attributes = "Domain=.starlink.com; Path=/; Secure; HttpOnly; SameSite=None"
        let header = [
            "Starlink.Com.Access.V1=chunks-2; Expires=Fri, 01 Jan 2100 00:00:00 GMT; \(attributes)",
            "Starlink.Com.Access.V1C1=eyJhbGciOi.uno-_~; \(attributes)", "Starlink.Com.Access.V1C2=dos%3D%3D; \(attributes)",
            "XSRF-TOKEN=; Expires=Thu, 01 Jan 1970 00:00:00 GMT; Path=/"
        ].joined(separator: ", ")
        let url = try #require(URL(string: "https://api.starlink.com/auth-rp/auth/user"))
        #expect(URLSessionHTTPClient.cookies(in: ["Set-Cookie": header], from: url) == [
            "Starlink.Com.Access.V1": "chunks-2", "Starlink.Com.Access.V1C1": "eyJhbGciOi.uno-_~",
            "Starlink.Com.Access.V1C2": "dos%3D%3D", "XSRF-TOKEN": nil
        ])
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

/// Servidor HTTP que contesta siempre lo mismo y apunta lo que le piden.
private final class CannedServer: @unchecked Sendable {
    private let listener: NWListener
    private let lock = NSLock()
    private var received: [String] = []

    init(answer: String) async throws {
        listener = try NWListener(using: .tcp, on: .any)
        listener.newConnectionHandler = { [weak self] connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, _, _ in
                self?.note(String(decoding: data ?? Data(), as: UTF8.self))
                connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            listener.stateUpdateHandler = { if case .ready = $0 { continuation.resume() } }
            listener.start(queue: .global())
        }
    }

    deinit { listener.cancel() }

    var port: UInt16 { listener.port?.rawValue ?? 0 }
    var requests: [String] { lock.withLock { received } }

    private func note(_ request: String) { lock.withLock { received.append(request) } }
}
