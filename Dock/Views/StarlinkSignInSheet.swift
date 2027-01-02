import SwiftUI
import WebKit

/// La web de Starlink, para entrar en la cuenta. La contraseña se escribe en su página, no en Dock, que solo recoge la
/// sesión cuando se ha terminado de entrar.
struct StarlinkSignInSheet: View {
    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private static var address: String {
        #if DEBUG
        if let address = StarlinkSignInPage.launchAddress { return address }
        #endif
        return "https://www.starlink.com/account"
    }

    /// Se crea al abrir la hoja: un navegador pesa demasiado para hacer uno cada vez que se redibuja lo de detrás.
    @State private var page: StarlinkSignInPage?
    @State private var signIn = StarlinkSignIn()

    var body: some View {
        NavigationStack {
            Group {
                if let page { BrowserView(view: page.webView) } else { Color.clear }
            }
            .ignoresSafeArea(edges: .bottom)
            .overlay {
                if signIn.isChecking {
                    ProgressView("Comprobando tu cuenta…")
                        .padding(28)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                } else if let page {
                    PageLoadingIndicator(webView: page.webView)
                }
            }
            .safeAreaInset(edge: .top) {
                if let issue = signIn.issue { IssueBanner(message: issue).padding(.horizontal, DockTheme.margin) }
            }
            .navigationTitle("Tu cuenta de Starlink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        // Al deslizar por la página es fácil cerrarla sin querer a medio entrar.
        .interactiveDismissDisabled()
        .task {
            guard let page = StarlinkSignInPage(address: Self.address) else { return }
            self.page = page
            await signIn.run(in: model) { await page.session() }
            if !Task.isCancelled { dismiss() }
        }
    }
}

/// Página en la que se entra. No guarda nada: al cerrarla, el navegador lo olvida todo.
@MainActor
struct StarlinkSignInPage {
    let webView: WKWebView
    /// Las cookies de otros sitios no interesan.
    private let site: String

    init?(address: String) {
        guard let url = URL(string: address), let host = url.host() else { return nil }
        site = host.replacing("www.", with: "", maxReplacements: 1)
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.load(URLRequest(url: url))
    }

    /// La sesión que hay ahora mismo en la página, si ya se ha terminado de entrar.
    func session() async -> StarlinkSession? {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
            .filter { $0.domain == site || $0.domain.hasSuffix(".\(site)") }
        let session = StarlinkSession(cookies: Dictionary(cookies.map { ($0.name, $0.value) }) { _, last in last })
        return session.isComplete ? session : nil
    }
}

/// Gira mientras la página carga, para que no parezca que se ha quedado en blanco.
private struct PageLoadingIndicator: View {
    let webView: WKWebView

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            if webView.isLoading {
                ProgressView().padding(18).background(.regularMaterial, in: Circle())
            }
        }
        .allowsHitTesting(false)
    }
}

private struct BrowserView: UIViewRepresentable {
    let view: WKWebView

    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
