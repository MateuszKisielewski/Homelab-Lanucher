import SwiftUI
import WebKit

struct WebTabView: View {
    let tab: BrowserTab

    var body: some View {
        ZStack(alignment: .top) {
            if let webView = tab.webView {
                WebViewHost(webView: webView)
            }

            if let message = tab.errorMessage {
                errorView(message)
            }

            if tab.isLoading {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * max(0.05, tab.progress), height: 2)
                        .animation(.easeOut(duration: 0.2), value: tab.progress)
                }
                .frame(height: 2)
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            DownloadStatusView().padding(16)
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Text(tr("Can’t open this page", "Nie można otworzyć tej strony"))
                .font(.system(size: 17, weight: .semibold))
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if let url = tab.url {
                Text(url.absoluteString)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
            HStack {
                Button(tr("Try Again", "Spróbuj ponownie")) { tab.reload() }
                    .buttonStyle(.borderedProminent)
                Button(tr("Open in Browser", "Otwórz w przeglądarce")) { tab.openExternally() }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: 440)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.windowBackground)
    }
}

private struct WebViewHost: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> HostView { HostView() }

    func updateNSView(_ nsView: HostView, context: Context) {
        nsView.show(webView)
    }

    final class HostView: NSView {
        private weak var current: WKWebView?

        func show(_ webView: WKWebView) {
            guard current !== webView || webView.superview !== self else { return }
            if let current, current !== webView, current.superview === self {
                current.removeFromSuperview()
            }
            current = webView
            webView.frame = bounds
            webView.autoresizingMask = [.width, .height]
            addSubview(webView)
            window?.makeFirstResponder(webView)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let current { window?.makeFirstResponder(current) }
        }
    }
}

private struct DownloadStatusView: View {
    private let center = DownloadCenter.shared

    var body: some View {
        if let status = center.status {
            HStack(spacing: 10) {
                switch status {
                case .running(let name):
                    ProgressView().controlSize(.small)
                    Text(tr("Downloading \(name)…", "Pobieram \(name)…"))
                case .finished(let url):
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.online)
                    Text(tr("Saved \(url.lastPathComponent)", "Zapisano \(url.lastPathComponent)"))
                    Button(tr("Show in Finder", "Pokaż w Finderze")) {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                        center.dismiss()
                    }
                case .failed(let message):
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.offline)
                    Text(tr("Download failed: \(message)", "Pobieranie nie powiodło się: \(message)"))
                }
            }
            .font(.system(size: 12))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.tileBorder))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        }
    }
}
