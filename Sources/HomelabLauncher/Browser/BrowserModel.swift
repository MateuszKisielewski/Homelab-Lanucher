import AppKit
import Observation
import WebKit

struct TabIcon: Equatable {
    var symbol: String
    var color: ServiceColor
}

@MainActor
@Observable
final class BrowserModel {
    private(set) var tabs: [BrowserTab]
    private(set) var selectedID: UUID

    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored private var closedTabs: [ClosedTab] = []

    private struct ClosedTab {
        let url: URL
        let title: String
        let icon: TabIcon?
        let index: Int
    }

    init() {
        let home = BrowserTab()
        tabs = [home]
        selectedID = home.id
        installTabKeyMonitor()
    }

    private func installTabKeyMonitor() {
        let tabKeyCode: UInt16 = 48
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            guard event.keyCode == tabKeyCode,
                  modifiers == .control || modifiers == [.control, .shift] else { return event }
            let handled = MainActor.assumeIsolated {
                guard let self, let window = self.window, event.window === window,
                      window.attachedSheet == nil else { return false }
                self.selectNext(offset: modifiers.contains(.shift) ? -1 : 1)
                return true
            }
            return handled ? nil : event
        }
    }

    var selected: BrowserTab {
        tabs.first { $0.id == selectedID } ?? tabs[0]
    }

    var visibleWindow: NSWindow? {
        window?.isVisible == true ? window : nil
    }

    var isShowingOnlyHome: Bool {
        tabs.count == 1 && tabs[0].isHome
    }

    func select(_ tab: BrowserTab) {
        guard tabs.contains(where: { $0 === tab }) else { return }
        selectedID = tab.id
    }

    func select(index: Int) {
        guard tabs.indices.contains(index) else { return }
        selectedID = tabs[index].id
    }

    func selectLast() {
        select(index: tabs.count - 1)
    }

    func selectNext(offset: Int) {
        guard let current = tabs.firstIndex(where: { $0.id == selectedID }) else { return }
        select(index: (current + offset + tabs.count) % tabs.count)
    }

    func newHomeTab() {
        let tab = BrowserTab()
        tabs.append(tab)
        selectedID = tab.id
    }

    func openTab(url: URL, title: String, icon: TabIcon?) {
        let tab = BrowserTab(url: url, title: title, icon: icon, browser: self)
        tabs.append(tab)
        selectedID = tab.id
    }

    func openTab(url: URL, from opener: BrowserTab, inBackground: Bool) {
        let tab = BrowserTab(url: url, title: url.host() ?? "", icon: opener.icon, browser: self)
        insert(tab, after: opener)
        if !inBackground { selectedID = tab.id }
    }

    func openPopup(configuration: WKWebViewConfiguration, from opener: BrowserTab) -> WKWebView? {
        let tab = BrowserTab(popup: configuration, icon: opener.icon, browser: self)
        insert(tab, after: opener)
        selectedID = tab.id
        return tab.webView
    }

    func close(_ tab: BrowserTab) {
        guard let index = tabs.firstIndex(where: { $0 === tab }) else { return }

        if tabs.count == 1 {
            if tab.isHome {
                window?.performClose(nil)
                return
            }
            let home = BrowserTab()
            tabs.append(home)
        }

        if let url = tab.url {
            closedTabs.append(ClosedTab(url: url, title: tab.title, icon: tab.icon, index: index))
            closedTabs = closedTabs.suffix(20)
        }
        tabs.remove(at: index)
        if selectedID == tab.id {
            selectedID = tabs[min(index, tabs.count - 1)].id
        }
        tab.tearDown()
    }

    func closeOthers(than tab: BrowserTab) {
        for other in tabs where other !== tab {
            close(other)
        }
        select(tab)
    }

    func closeSelectedOrKeyWindow() {
        guard let key = NSApp.keyWindow else { return }
        if key === window {
            guard key.attachedSheet == nil else {
                NSSound.beep()
                return
            }
            close(selected)
        } else {
            key.performClose(nil)
        }
    }

    func reopenClosedTab() {
        guard let closed = closedTabs.popLast() else { return }
        let tab = BrowserTab(url: closed.url, title: closed.title, icon: closed.icon, browser: self)
        tabs.insert(tab, at: min(closed.index, tabs.count))
        selectedID = tab.id
    }

    func confirmClearWebsiteData() {
        let alert = NSAlert()
        alert.messageText = tr("Clear website data?", "Wyczyścić dane stron?")
        alert.informativeText = tr(
            "You will be signed out of every panel opened in the app, and trusted certificates will be forgotten.",
            "Wylogujesz się ze wszystkich paneli otwieranych w aplikacji, a zaufane certyfikaty zostaną zapomniane."
        )
        alert.alertStyle = .warning
        alert.addButton(withTitle: tr("Clear", "Wyczyść"))
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        clearWebsiteData()
    }

    func clearWebsiteData() {
        CertificateTrust.forgetAll()
        LoginStore.forgetAll()
        Task {
            await WKWebsiteDataStore.default().removeData(
                ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
            for tab in tabs { tab.reload() }
        }
    }

    private func insert(_ tab: BrowserTab, after opener: BrowserTab) {
        let index = tabs.firstIndex { $0 === opener }.map { $0 + 1 } ?? tabs.count
        tabs.insert(tab, at: index)
    }
}
