import AppKit
import SwiftUI

@main
struct HomelabLauncherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @ViewState private var model = AppModel()
    @AppStorage(SettingsKey.showMenuBarExtra) private var showMenuBarExtra = true

    init() {
        Localizer.shared.applyToSystemMenus()
    }

    var body: some Scene {
        Window("Homelab", id: WindowID.main) {
            MainView()
                .environment(model)
                .frame(minWidth: 720, idealWidth: 1100, minHeight: 420, idealHeight: 720)
        }
        .defaultSize(width: 1100, height: 720)
        .windowResizability(.contentMinSize)
        .commands {
            AppCommands(model: model)
        }

        MenuBarExtra(isInserted: $showMenuBarExtra) {
            MenuBarView()
                .environment(model)
        } label: {
            Image(nsImage: RouterGlyph.menuBarImage)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}

enum WindowID {
    static let main = "main"
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        AppAppearance.applyCurrent()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        DockVisibility.update()
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            NewTabButton(browser: model.browser)
            NewServiceButton(model: model)
        }
        CommandGroup(replacing: .saveItem) {
            Button(tr("Close Tab", "Zamknij kartę")) { model.browser.closeSelectedOrKeyWindow() }
                .keyboardShortcut("w")
            Button(tr("Close Window", "Zamknij okno")) { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
            Button(tr("Reopen Closed Tab", "Przywróć zamkniętą kartę")) { model.browser.reopenClosedTab() }
                .keyboardShortcut("t", modifiers: [.command, .shift])
        }
        CommandGroup(after: .newItem) {
            Divider()
            Button(tr("Export Services…", "Eksportuj usługi…")) { model.exportServices() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button(tr("Import Services…", "Importuj usługi…")) { model.importServices() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
        }
        CommandGroup(before: .toolbar) {
            Button(tr("Reload", "Odśwież")) { model.reload() }
                .keyboardShortcut("r")
            Button(tr("Back", "Wstecz")) { model.browser.selected.goBack() }
                .keyboardShortcut("[")
            Button(tr("Forward", "Dalej")) { model.browser.selected.goForward() }
                .keyboardShortcut("]")
            Divider()
            Button(tr("Zoom In", "Powiększ")) { model.browser.selected.zoom(by: 1.1) }
                .keyboardShortcut("+")
            Button(tr("Zoom Out", "Pomniejsz")) { model.browser.selected.zoom(by: 1 / 1.1) }
                .keyboardShortcut("-")
            Button(tr("Actual Size", "Rozmiar rzeczywisty")) { model.browser.selected.resetZoom() }
                .keyboardShortcut("0")
            Divider()
            AppearancePicker(style: .inline)
            Divider()
        }
        CommandMenu(tr("Services", "Usługi")) {
            Button(tr("Check Now", "Sprawdź teraz")) { model.refresh() }
        }
        CommandMenu(tr("Tabs", "Karty")) {
            Button(tr("Next Tab", "Następna karta")) { model.browser.selectNext(offset: 1) }
                .keyboardShortcut(.tab, modifiers: .control)
            Button(tr("Previous Tab", "Poprzednia karta")) { model.browser.selectNext(offset: -1) }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
            Divider()
            ForEach(1..<9) { number in
                Button(tr("Tab \(number)", "Karta \(number)")) { model.browser.select(index: number - 1) }
                    .keyboardShortcut(KeyEquivalent(Character("\(number)")))
            }
            Button(tr("Last Tab", "Ostatnia karta")) { model.browser.selectLast() }
                .keyboardShortcut("9")
        }
    }
}

private struct NewTabButton: View {
    let browser: BrowserModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(tr("New Tab", "Nowa karta")) {
            openWindow(id: WindowID.main)
            browser.newHomeTab()
        }
        .keyboardShortcut("t")
    }
}

private struct NewServiceButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(tr("New Service…", "Nowa usługa…")) {
            openWindow(id: WindowID.main)
            model.editor = .new
        }
        .keyboardShortcut("n")
    }
}
