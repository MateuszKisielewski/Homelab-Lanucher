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

    var editor: EditorTarget?

    init() {
        monitor.start { [store] in store.services }
        store.onChange = { [weak self] in
            Task { await self?.monitor.checkAll() }
        }
    }

    func open(_ service: Service) {
        guard let url = service.url else { return }
        NSWorkspace.shared.open(url)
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
        alert.messageText = "Usunąć „\(service.name)”?"
        alert.informativeText = "Usługa zniknie z launchera. Tej operacji nie można cofnąć."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Usuń").hasDestructiveAction = true
        alert.addButton(withTitle: "Anuluj")
        if alert.runModal() == .alertFirstButtonReturn {
            store.delete(service)
        }
    }

    func exportServices() {
        let panel = NSSavePanel()
        panel.title = "Eksportuj usługi"
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "homelab-services.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try store.exportData().write(to: url, options: .atomic)
        } catch {
            showError("Nie udało się wyeksportować usług.", error)
        }
    }

    func importServices() {
        let panel = NSOpenPanel()
        panel.title = "Importuj usługi"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let imported: [Service]
        do {
            imported = try ServiceStore.decodeImport(Data(contentsOf: url))
        } catch {
            showError("Ten plik nie wygląda na eksport z Homelab Launchera.", error)
            return
        }

        let alert = NSAlert()
        alert.messageText = "Zaimportować \(imported.count) usług?"
        alert.informativeText = "„Scal” dopisze nowe usługi i zaktualizuje istniejące. „Zastąp” usunie obecną listę."
        alert.addButton(withTitle: "Scal")
        alert.addButton(withTitle: "Zastąp")
        alert.addButton(withTitle: "Anuluj")
        switch alert.runModal() {
        case .alertFirstButtonReturn: store.importServices(imported, replace: false)
        case .alertSecondButtonReturn: store.importServices(imported, replace: true)
        default: break
        }
    }

    func confirmResetToSamples() {
        let alert = NSAlert()
        alert.messageText = "Przywrócić przykładowe usługi?"
        alert.informativeText = "Obecna lista zostanie zastąpiona. Najpierw możesz ją wyeksportować."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Przywróć")
        alert.addButton(withTitle: "Anuluj")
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
