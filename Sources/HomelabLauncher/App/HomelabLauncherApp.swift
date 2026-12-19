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
            ContentView()
                .environment(model)
                .frame(minWidth: 720, idealWidth: 760, minHeight: 420, idealHeight: 470)
        }
        .defaultSize(width: 760, height: 470)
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
            NewServiceButton(model: model)
        }
        CommandGroup(after: .newItem) {
            Divider()
            Button(tr("Export Services…", "Eksportuj usługi…")) { model.exportServices() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button(tr("Import Services…", "Importuj usługi…")) { model.importServices() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
        }
        CommandGroup(before: .toolbar) {
            AppearancePicker(style: .inline)
            Divider()
        }
        CommandMenu(tr("Services", "Usługi")) {
            Button(tr("Check Now", "Sprawdź teraz")) { model.refresh() }
                .keyboardShortcut("r")
        }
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
