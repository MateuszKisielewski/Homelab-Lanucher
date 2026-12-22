import AppKit
import Observation
import WebKit

@MainActor
@Observable
final class DownloadCenter: NSObject, WKDownloadDelegate {
    static let shared = DownloadCenter()

    enum Status: Equatable {
        case running(String)
        case finished(URL)
        case failed(String)
    }

    private(set) var status: Status?

    @ObservationIgnored private var items: [ObjectIdentifier: Item] = [:]
    @ObservationIgnored private var hideTask: Task<Void, Never>?

    private struct Item {
        let download: WKDownload
        let tab: BrowserTab
        var temporary: URL?
        var destination: URL?
    }

    func track(_ download: WKDownload, tab: BrowserTab) {
        items[ObjectIdentifier(download)] = Item(download: download, tab: tab)
        download.delegate = self
    }

    func dismiss() {
        hideTask?.cancel()
        status = nil
    }

    func download(
        _ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String
    ) async -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename
        panel.directoryURL = .downloadsDirectory
        panel.canCreateDirectories = true
        let answer: NSApplication.ModalResponse
        if let window = items[ObjectIdentifier(download)]?.tab.hostWindow {
            answer = await panel.beginSheetModal(for: window)
        } else {
            answer = panel.runModal()
        }
        guard answer == .OK, let destination = panel.url else {
            items[ObjectIdentifier(download)] = nil
            return nil
        }

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let temporary = folder.appending(path: "download")
        items[ObjectIdentifier(download)]?.temporary = temporary
        items[ObjectIdentifier(download)]?.destination = destination
        show(.running(destination.lastPathComponent))
        return temporary
    }

    func download(
        _ download: WKDownload, respondTo challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard let tab = items[ObjectIdentifier(download)]?.tab else { return (.performDefaultHandling, nil) }
        return await tab.respond(to: challenge)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let item = items.removeValue(forKey: ObjectIdentifier(download)),
              let temporary = item.temporary, let destination = item.destination else { return }
        do {
            if FileManager.default.fileExists(atPath: destination.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: temporary, to: destination)
            show(.finished(destination))
        } catch {
            show(.failed(error.localizedDescription))
        }
        try? FileManager.default.removeItem(at: temporary.deletingLastPathComponent())
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        guard let item = items.removeValue(forKey: ObjectIdentifier(download)) else { return }
        if let temporary = item.temporary {
            try? FileManager.default.removeItem(at: temporary.deletingLastPathComponent())
        }
        show(.failed(error.localizedDescription))
    }

    private func show(_ new: Status) {
        hideTask?.cancel()
        status = new
        if case .running = new { return }
        hideTask = Task {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            status = nil
        }
    }
}
