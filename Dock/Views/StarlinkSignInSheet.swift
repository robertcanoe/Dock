import SwiftUI
import WebKit

/// La web de Starlink, para entrar en la cuenta. La contraseña se escribe en su página, no en Dock, que solo recoge la
/// sesión cuando se ha terminado de entrar.
struct StarlinkSignInSheet: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    /// Se crea al abrir la hoja: un navegador pesa demasiado para hacer uno cada vez que se redibuja lo de detrás.
    @State private var page: StarlinkSignInPage?
    @State private var isChecking = false
    @State private var issue: String?

    var body: some View {
        NavigationStack {
            Group {
                if let page { BrowserView(view: page.webView) } else { Color.clear }
            }
            .ignoresSafeArea(edges: .bottom)
            .overlay {
                if isChecking {
                    ProgressView("Comprobando tu cuenta…")
                        .padding(28)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
            .safeAreaInset(edge: .top) {
                if let issue { IssueBanner(message: issue).padding(.horizontal, DockTheme.margin) }
            }
            .navigationTitle("Tu cuenta de Starlink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        .task {
            guard let page = StarlinkSignInPage(address: "https://www.starlink.com/account") else { return }
            self.page = page
            for await session in page.sessions {
                if await isAccepted(session) { return dismiss() }
            }
        }
    }

    /// La sesión se va completando mientras la página termina de cargar: si todavía no vale, se prueba con la siguiente.
    private func isAccepted(_ session: StarlinkSession) async -> Bool {
        isChecking = true
        defer { isChecking = false }
        do {
            _ = try await model.connectStarlink(with: session)
            return true
        } catch {
            let isIn = model.starlinkAccount != nil && !model.isStarlinkSessionExpired
            issue = isIn ? "Has entrado, pero no se ha podido leer tu antena. \(error.localizedDescription)"
                : error as? StarlinkError == .expiredSession ? nil : error.localizedDescription
            return false
        }
    }
}

/// Página en la que se entra y cookies que va dejando. No guarda nada: al cerrarla, el navegador lo olvida todo.
@MainActor
private final class StarlinkSignInPage: NSObject, WKHTTPCookieStoreObserver {
    let webView: WKWebView
    /// Una por cada cambio, desde que se ha terminado de entrar.
    let sessions: AsyncStream<StarlinkSession>

    private let continuation: AsyncStream<StarlinkSession>.Continuation
    private var last: StarlinkSession?

    init?(address: String) {
        guard let url = URL(string: address) else { return nil }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: configuration)
        (sessions, continuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
        configuration.websiteDataStore.httpCookieStore.add(self)
        webView.load(URLRequest(url: url))
    }

    func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        Task {
            let cookies = await cookieStore.allCookies().filter { $0.domain.hasSuffix("starlink.com") }
            let session = StarlinkSession(cookies: Dictionary(cookies.map { ($0.name, $0.value) }) { _, last in last })
            guard session.isComplete, session != last else { return }
            last = session
            continuation.yield(session)
        }
    }
}

private struct BrowserView: UIViewRepresentable {
    let view: WKWebView

    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
