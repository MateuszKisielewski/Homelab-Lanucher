import AppKit

@MainActor
enum ExternalLink {
    static func open(_ url: URL, requestedBy source: String?, in window: NSWindow?) async -> Bool {
        guard !ServiceAddress.isBlocked(url),
              let application = NSWorkspace.shared.urlForApplication(toOpen: url) else { return false }

        let name = FileManager.default.displayName(atPath: application.path(percentEncoded: false))
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = tr("Open this link in \(name)?", "Otworzyć ten link w programie \(name)?")
        let link = String(url.absoluteString.prefix(300))
        if let source {
            alert.informativeText = tr(
                "The page \(source) wants to open another app:\n\n\(link)",
                "Strona \(source) chce otworzyć inny program:\n\n\(link)")
        } else {
            alert.informativeText = link
        }
        alert.addButton(withTitle: tr("Cancel", "Anuluj"))
        alert.addButton(withTitle: tr("Open", "Otwórz"))

        let answer: NSApplication.ModalResponse
        if let window {
            answer = await alert.beginSheetModal(for: window)
        } else {
            answer = alert.runModal()
        }
        guard answer == .alertSecondButtonReturn else { return false }
        return NSWorkspace.shared.open(url)
    }
}
