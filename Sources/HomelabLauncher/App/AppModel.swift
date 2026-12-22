import AppKit
import Observation
import UniformTypeIdentifiers

enum EditorTarget: Identifiable {
    case new
    case edit(Service)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let service): service.id.uuidString
        }
    }
}

@MainActor
@Observable
final class AppModel {
    let store = ServiceStore()
    let monitor = StatusMonitor()
    let browser = BrowserModel()

    var editor: EditorTarget?

    init() {
        monitor.start { [store] in store.services }
        store.onChange = { [weak self] in
            Task { await self?.monitor.checkAll() }
        }
    }

    func open(_ service: Service) {
        guard let url = service.url else { return }
        guard ServiceAddress.isWeb(url) else {
            openExternalApp(url)
            return
        }
        browser.openTab(
            url: url, title: service.name,
            icon: TabIcon(symbol: service.symbol, color: service.color))
    }

    func openInBrowser(_ service: Service) {
        guard let url = service.url else { return }
        if ServiceAddress.isWeb(url) {
            NSWorkspace.shared.open(url)
        } else {
            openExternalApp(url)
        }
    }

    private func openExternalApp(_ url: URL) {
        Task {
            _ = await ExternalLink.open(url, requestedBy: nil, in: browser.visibleWindow)
        }
    }

    func reload() {
        if browser.selected.isHome {
            refresh()
        } else {
            browser.selected.reload()
        }
    }

    func copyAddress(_ service: Service) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(service.url?.absoluteString ?? service.address, forType: .string)
    }

    func refresh() {
        Task { await refreshNow() }
    }

    func refreshNow() async {
        await monitor.checkAll()
    }

    func confirmDelete(_ service: Service) {
        let alert = NSAlert()
        alert.messageText = tr("Delete “\(service.name)”?", "Usunąć „\(service.name)”?")
        alert.informativeText = tr("The service will be removed from the launcher. This can’t be undone.", "Usługa zniknie z launchera. Tej operacji nie można cofnąć.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: tr("Delete", "Usuń")).hasDestructiveAction = true
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        if alert.runModal() == .alertFirstButtonReturn {
            store.delete(service)
        }
    }

    func exportServices() {
        let panel = NSSavePanel()
        panel.title = tr("Export Services", "Eksportuj usługi")
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "homelab-services.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try store.exportData().write(to: url, options: .atomic)
        } catch {
            showError(tr("Couldn’t export services.", "Nie udało się wyeksportować usług."), error)
        }
    }

    func importServices() {
        let panel = NSOpenPanel()
        panel.title = tr("Import Services", "Importuj usługi")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let imported: [Service]
        do {
            imported = try ServiceStore.decodeImport(Data(contentsOf: url))
        } catch {
            showError(tr("This file doesn’t look like a Homelab Launcher export.", "Ten plik nie wygląda na eksport z Homelab Launchera."), error)
            return
        }

        let alert = NSAlert()
        alert.messageText = tr("Import \(imported.count) services?", "Zaimportować \(imported.count) usług?")
        alert.informativeText = tr("“Merge” adds new services and updates existing ones. “Replace” removes the current list.", "„Scal” dopisze nowe usługi i zaktualizuje istniejące. „Zastąp” usunie obecną listę.")
        alert.addButton(withTitle: tr("Merge", "Scal"))
        alert.addButton(withTitle: tr("Replace", "Zastąp"))
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: store.importServices(imported, replace: false)
        case .alertSecondButtonReturn: store.importServices(imported, replace: true)
        default: break
        }
    }

    func confirmResetToSamples() {
        let alert = NSAlert()
        alert.messageText = tr("Restore the example service?", "Przywrócić przykładowe usługi?")
        alert.informativeText = tr("The current list will be replaced. You can export it first.", "Obecna lista zostanie zastąpiona. Najpierw możesz ją wyeksportować.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: tr("Restore", "Przywróć"))
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        if alert.runModal() == .alertFirstButtonReturn {
            store.resetToSamples()
        }
    }

    private func showError(_ message: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
    }
}
