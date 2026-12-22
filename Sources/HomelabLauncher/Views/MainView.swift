import SwiftUI

struct MainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let browser = model.browser
        let tab = browser.selected

        VStack(spacing: 0) {
            TabBar(browser: browser)

            if tab.isHome {
                ContentView().id(tab.id)
            } else {
                WebTabView(tab: tab)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.windowBackground)
        .background(WindowAccessor { window in
            if let window { browser.window = window }
        })
        .toolbar {
            if !tab.isHome {
                ToolbarItemGroup(placement: .navigation) {
                    Button { tab.goBack() } label: { Image(systemName: "chevron.left") }
                        .disabled(!tab.canGoBack)
                        .help(tr("Back (⌘[)", "Wstecz (⌘[)"))
                        .accessibilityLabel(tr("Back", "Wstecz"))
                    Button { tab.goForward() } label: { Image(systemName: "chevron.right") }
                        .disabled(!tab.canGoForward)
                        .help(tr("Forward (⌘])", "Dalej (⌘])"))
                        .accessibilityLabel(tr("Forward", "Dalej"))
                    Button { tab.isLoading ? tab.stop() : tab.reload() } label: {
                        Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                    }
                    .help(tab.isLoading ? tr("Stop", "Zatrzymaj") : tr("Reload (⌘R)", "Odśwież (⌘R)"))
                    .accessibilityLabel(tab.isLoading ? tr("Stop", "Zatrzymaj") : tr("Reload", "Odśwież"))
                }
            }

            ToolbarItem(placement: .principal) {
                if tab.isHome {
                    Text("Homelab")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                } else {
                    AddressLabel(tab: tab)
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if tab.isHome {
                    Button { model.editor = .new } label: { Image(systemName: "plus") }
                        .help(tr("Add service (⌘N)", "Dodaj usługę (⌘N)"))
                        .accessibilityLabel(tr("Add service", "Dodaj usługę"))
                } else {
                    Button { tab.openExternally() } label: { Image(systemName: "safari") }
                        .help(tr("Open in Browser", "Otwórz w przeglądarce"))
                        .accessibilityLabel(tr("Open in Browser", "Otwórz w przeglądarce"))
                }

                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .help(tr("Settings (⌘,)", "Ustawienia (⌘,)"))
            }
        }
        .toolbar(removing: .title)
        .onAppear { DockVisibility.mainWindowDidAppear() }
        .onDisappear { DockVisibility.mainWindowDidDisappear() }
        .sheet(item: $model.editor) { target in
            ServiceEditorView(target: target)
                .environment(model)
        }
    }
}

private struct AddressLabel: View {
    let tab: BrowserTab

    private var isEncrypted: Bool { tab.url?.scheme?.lowercased() == "https" }

    private var address: String {
        guard let url = tab.url, ServiceAddress.isWeb(url), let host = url.host() else {
            return String((tab.url?.absoluteString ?? "about:blank").prefix(80))
        }
        return url.port.map { "\(host):\($0)" } ?? host
    }

    private var securityHelp: String {
        guard isEncrypted else { return tr("The connection is not encrypted", "Połączenie nie jest szyfrowane") }
        if let url = tab.url, CertificateTrust.hasException(for: url) {
            return tr("Encrypted, certificate trusted by you", "Szyfrowane, certyfikat zaufany przez Ciebie")
        }
        return tr("Encrypted connection", "Połączenie szyfrowane")
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isEncrypted ? "lock.fill" : "lock.open")
                .font(.system(size: 10))
                .accessibilityLabel(securityHelp)
            Text(address)
                .font(.system(size: 12))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(minWidth: 160, maxWidth: 420)
        .help("\(tab.url?.absoluteString ?? "")\n\(securityHelp)")
        .contextMenu {
            Button(tr("Copy Address", "Kopiuj adres")) { tab.copyAddress() }
        }
    }
}
