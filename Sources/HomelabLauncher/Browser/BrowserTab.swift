import AppKit
import Observation
import WebKit

@MainActor
@Observable
final class BrowserTab: NSObject, Identifiable {
    let id = UUID()
    let icon: TabIcon?

    private(set) var webView: WKWebView?
    private(set) var url: URL?
    private(set) var isLoading = false
    private(set) var progress: Double = 0
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var errorMessage: String?
    private var pageTitle = ""
    private let fallbackTitle: String

    @ObservationIgnored private weak var browser: BrowserModel?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var rejectedCertificates: Set<String> = []
    @ObservationIgnored private var externalLinksBlocked = false
    @ObservationIgnored private var pageAlertCount = 0
    @ObservationIgnored private var pageAlertsBlocked = false

    var isHome: Bool { webView == nil }
    var hostWindow: NSWindow? { browser?.window }

    var title: String {
        if isHome { return "Homelab" }
        if !pageTitle.isEmpty { return pageTitle }
        if !fallbackTitle.isEmpty { return fallbackTitle }
        return url?.host() ?? tr("New Tab", "Nowa karta")
    }

    override init() {
        icon = nil
        fallbackTitle = ""
        super.init()
    }

    init(url: URL, title: String, icon: TabIcon?, browser: BrowserModel) {
        self.icon = icon
        self.browser = browser
        fallbackTitle = title
        super.init()
        self.url = url
        attach(WKWebView(frame: .zero, configuration: Self.makeConfiguration()))
        webView?.load(URLRequest(url: url))
    }

    init(popup configuration: WKWebViewConfiguration, icon: TabIcon?, browser: BrowserModel) {
        self.icon = icon
        self.browser = browser
        fallbackTitle = ""
        super.init()
        attach(WKWebView(frame: .zero, configuration: configuration))
    }

    private static func makeConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.applicationNameForUserAgent = "Version/18.5 Safari/605.1.15"
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        return configuration
    }

    private func attach(_ view: WKWebView) {
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.allowsMagnification = true
        webView = view

        observations = [
            view.observe(\.title) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.pageTitle = view.title ?? "" }
            },
            view.observe(\.url) { [weak self] view, _ in
                MainActor.assumeIsolated {
                    if let url = view.url { self?.url = url }
                }
            },
            view.observe(\.isLoading) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.isLoading = view.isLoading }
            },
            view.observe(\.estimatedProgress) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.progress = view.estimatedProgress }
            },
            view.observe(\.canGoBack) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoBack = view.canGoBack }
            },
            view.observe(\.canGoForward) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoForward = view.canGoForward }
            },
        ]
    }

    func tearDown() {
        observations = []
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
        webView?.removeFromSuperview()
        webView = nil
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func stop() { webView?.stopLoading() }

    func reload() {
        guard let webView else { return }
        rejectedCertificates = []
        externalLinksBlocked = false
        pageAlertCount = 0
        pageAlertsBlocked = false
        if errorMessage != nil || webView.url == nil {
            errorMessage = nil
            if let url { webView.load(URLRequest(url: url)) }
        } else {
            webView.reload()
        }
    }

    func zoom(by factor: Double) {
        guard let webView else { return }
        webView.pageZoom = min(max(webView.pageZoom * factor, 0.5), 3)
    }

    func resetZoom() { webView?.pageZoom = 1 }

    func openExternally() {
        if let url, ServiceAddress.isWeb(url) { NSWorkspace.shared.open(url) }
    }

    func copyAddress() {
        guard let url else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    private func askToOpenExternally(_ target: URL, from frame: WKFrameInfo) {
        guard !externalLinksBlocked, let browser, let window = browser.visibleWindow else { return }
        externalLinksBlocked = true
        let host = frame.securityOrigin.host
        Task {
            browser.select(self)
            let opened = await ExternalLink.open(
                target, requestedBy: host.isEmpty ? "about:blank" : host, in: window)
            if opened { externalLinksBlocked = false }
        }
    }

    private func present(_ alert: NSAlert) async -> NSApplication.ModalResponse? {
        guard let browser, let window = browser.window else { return nil }
        browser.select(self)
        return await alert.beginSheetModal(for: window)
    }

    private func presentFromPage(_ alert: NSAlert) async -> NSApplication.ModalResponse? {
        while !pageAlertsBlocked, let window = browser?.window, window.attachedSheet != nil {
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard !pageAlertsBlocked, webView != nil else { return nil }
        pageAlertCount += 1
        if pageAlertCount > 1 {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = tr(
                "Don’t show more messages from this page",
                "Nie pokazuj więcej komunikatów z tej strony")
        }
        let answer = await present(alert)
        if pageAlertCount > 1, alert.suppressionButton?.state == .on { pageAlertsBlocked = true }
        return answer
    }

    private func showError(_ error: Error) {
        let error = error as NSError
        if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled { return }
        if error.domain == "WebKitErrorDomain" && error.code == 102 { return }
        if let failed = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL { url = failed }
        errorMessage = Self.message(for: error)
    }

    private static func message(for error: NSError) -> String {
        guard error.domain == NSURLErrorDomain else { return error.localizedDescription }
        switch error.code {
        case NSURLErrorCannotConnectToHost:
            return tr(
                "The service is not responding. Check that it is running and that the port is correct.",
                "Usługa nie odpowiada. Sprawdź, czy działa i czy port jest poprawny.")
        case NSURLErrorTimedOut:
            return tr("The service took too long to respond.", "Usługa zbyt długo nie odpowiadała.")
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
            return tr("No server was found at this address.", "Nie znaleziono serwera pod tym adresem.")
        case NSURLErrorNotConnectedToInternet:
            return tr("This Mac is not connected to the network.", "Ten Mac nie jest połączony z siecią.")
        case NSURLErrorNetworkConnectionLost:
            return tr(
                "The service closed the connection. It may require https:// instead of http://.",
                "Usługa przerwała połączenie. Być może wymaga https:// zamiast http://.")
        case NSURLErrorSecureConnectionFailed:
            return tr(
                "A secure connection couldn’t be made. The service may use http:// instead of https://.",
                "Nie udało się nawiązać bezpiecznego połączenia. Być może usługa używa http:// zamiast https://.")
        case NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
             NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorServerCertificateNotYetValid:
            return tr(
                "The certificate of this service is not trusted.",
                "Certyfikat tej usługi nie jest zaufany.")
        default:
            return error.localizedDescription
        }
    }

    func respond(
        to challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        switch challenge.protectionSpace.authenticationMethod {
        case NSURLAuthenticationMethodServerTrust:
            return await respondToServerTrust(challenge)
        case NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest:
            return await respondToLogin(challenge)
        default:
            return (.performDefaultHandling, nil)
        }
    }

    private func respondToServerTrust(
        _ challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard let trust = space.serverTrust,
              let fingerprint = CertificateTrust.fingerprint(of: trust) else {
            return (.performDefaultHandling, nil)
        }
        if await CertificateTrust.isTrustedBySystem(trust) {
            return (.performDefaultHandling, nil)
        }

        let key = CertificateTrust.key(host: space.host, port: space.port)
        let rejection = "\(key) \(fingerprint)"
        if rejectedCertificates.contains(rejection) {
            return (.performDefaultHandling, nil)
        }

        let accepted = await CertificateTrust.isAccepted(key: key, fingerprint: fingerprint) { alert in
            await self.present(alert)
        }
        if accepted {
            return (.useCredential, URLCredential(trust: trust))
        }
        rejectedCertificates.insert(rejection)
        return (.performDefaultHandling, nil)
    }

    private func respondToLogin(
        _ challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        if challenge.previousFailureCount > 0 {
            LoginStore.forget(space)
        } else if let known = LoginStore.login(for: space) {
            return (.useCredential, known)
        }

        let host = CertificateTrust.key(host: challenge.protectionSpace.host, port: challenge.protectionSpace.port)
        let user = NSTextField(frame: NSRect(x: 0, y: 32, width: 260, height: 24))
        user.placeholderString = tr("User name", "Nazwa użytkownika")
        let password = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        password.placeholderString = tr("Password", "Hasło")
        user.nextKeyView = password
        let fields = NSView(frame: NSRect(x: 0, y: 0, width: 260, height: 56))
        fields.addSubview(user)
        fields.addSubview(password)

        let alert = NSAlert()
        alert.messageText = tr("Sign in to \(host)", "Zaloguj się do \(host)")
        if challenge.previousFailureCount > 0 {
            alert.informativeText = tr("Wrong user name or password.", "Nieprawidłowa nazwa użytkownika lub hasło.")
        } else if challenge.protectionSpace.protocol == "http" {
            alert.informativeText = tr("The connection is not encrypted.", "Połączenie nie jest szyfrowane.")
        }
        alert.accessoryView = fields
        alert.window.initialFirstResponder = user
        alert.addButton(withTitle: tr("Sign In", "Zaloguj"))
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))

        guard await presentFromPage(alert) == .alertFirstButtonReturn else {
            return (.rejectProtectionSpace, nil)
        }
        let credential = URLCredential(
            user: user.stringValue, password: password.stringValue, persistence: .none)
        LoginStore.remember(credential, for: space)
        return (.useCredential, credential)
    }
}

extension BrowserTab: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard let target = navigationAction.request.url, let scheme = target.scheme?.lowercased() else {
            return .cancel
        }
        if navigationAction.shouldPerformDownload { return .download }

        let isLink = navigationAction.navigationType == .linkActivated
        guard ["http", "https", "about", "blob", "data"].contains(scheme) else {
            if isLink { askToOpenExternally(target, from: navigationAction.sourceFrame) }
            return .cancel
        }
        if isLink && navigationAction.modifierFlags.contains(.command) && scheme.hasPrefix("http") {
            browser?.openTab(url: target, from: self, inBackground: !navigationAction.modifierFlags.contains(.shift))
            return .cancel
        }
        return .allow
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        if let response = navigationResponse.response as? HTTPURLResponse,
           let disposition = response.value(forHTTPHeaderField: "Content-Disposition"),
           disposition.lowercased().hasPrefix("attachment") {
            return .download
        }
        return navigationResponse.canShowMIMEType ? .allow : .download
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        DownloadCenter.shared.track(download, tab: self)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        DownloadCenter.shared.track(download, tab: self)
    }

    func webView(
        _ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        await respond(to: challenge)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        errorMessage = nil
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) {
        showError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        errorMessage = tr("The page stopped responding.", "Strona przestała działać.")
    }
}

extension BrowserTab: WKUIDelegate {
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        browser?.openPopup(configuration: configuration, from: self)
    }

    func webViewDidClose(_ webView: WKWebView) {
        browser?.close(self)
    }

    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async {
        let alert = pageAlert(message, frame)
        alert.addButton(withTitle: "OK")
        _ = await presentFromPage(alert)
    }

    func webView(
        _ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async -> Bool {
        let alert = pageAlert(message, frame)
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        return await presentFromPage(alert) == .alertFirstButtonReturn
    }

    func webView(
        _ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?, initiatedByFrame frame: WKFrameInfo
    ) async -> String? {
        let alert = pageAlert(prompt, frame)
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = defaultText ?? ""
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        return await presentFromPage(alert) == .alertFirstButtonReturn ? field.stringValue : nil
    }

    func webView(
        _ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo
    ) async -> [URL]? {
        guard let window = browser?.window else { return nil }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        return await panel.beginSheetModal(for: window) == .OK ? panel.urls : nil
    }

    private func pageAlert(_ message: String, _ frame: WKFrameInfo) -> NSAlert {
        let alert = NSAlert()
        let host = frame.securityOrigin.host
        alert.messageText = tr("Message from \(host)", "Komunikat od \(host)")
        alert.informativeText = message
        return alert
    }
}
