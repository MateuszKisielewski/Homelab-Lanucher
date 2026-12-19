import AppKit

@MainActor
enum DockVisibility {
    private static var mainWindowVisible = false

    static func mainWindowDidAppear() {
        mainWindowVisible = true
        update()
    }

    static func mainWindowDidDisappear() {
        mainWindowVisible = false
        update()
    }

    static func update() {
        let menuBarIconShown = UserDefaults.standard.object(forKey: SettingsKey.showMenuBarExtra) as? Bool ?? true
        let policy: NSApplication.ActivationPolicy =
            (mainWindowVisible || !menuBarIconShown) ? .regular : .accessory

        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        if policy == .regular {
            NSApp.activate()
        }
    }
}
