import AppKit
import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    private var onlineCount: Int {
        model.store.services.filter { model.monitor.status(for: $0) == .online }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Homelab").font(.headline)
                Spacer()
                Text("\(onlineCount)/\(model.store.services.count) online")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider().padding(.horizontal, 8)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.store.services) { service in
                        MenuRow(service: service, status: model.monitor.status(for: service)) {
                            model.open(service)
                            showMainWindow()
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 420)
            .fixedSize(horizontal: false, vertical: true)

            Divider().padding(.horizontal, 8)

            VStack(spacing: 0) {
                MenuActionRow(title: tr("Open Window", "Otwórz okno"), systemImage: "square.grid.2x2") {
                    showMainWindow()
                }
                MenuActionRow(title: tr("Check Now", "Sprawdź teraz"), systemImage: "arrow.clockwise") {
                    model.refresh()
                }
                MenuActionRow(title: tr("Quit", "Zakończ"), systemImage: "power") {
                    NSApp.terminate(nil)
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.horizontal, 4)
        .frame(width: panelWidth)
    }

    private func showMainWindow() {
        dismiss()
        openWindow(id: WindowID.main)
        NSApp.activate()
    }

    private var panelWidth: CGFloat {
        let widestText = model.store.services
            .map { MenuRow.textWidth(name: $0.name, host: $0.displayHost) }
            .max() ?? 0
        let fixed: CGFloat = 16 + 24 + 40 + 16 + 7 + 8 + 4
        return min(max(300, (widestText + fixed).rounded(.up)), 600)
    }
}

private struct MenuRow: View {
    static let nameFontSize: CGFloat = 13
    static let hostFontSize: CGFloat = 11

    static func textWidth(name: String, host: String) -> CGFloat {
        let nameFont = NSFont.systemFont(ofSize: nameFontSize)
        let hostFont = NSFont.monospacedSystemFont(ofSize: hostFontSize, weight: .regular)
        return (name as NSString).size(withAttributes: [.font: nameFont]).width
            + (host as NSString).size(withAttributes: [.font: hostFont]).width
    }

    let service: Service
    let status: ServiceStatus
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ServiceIcon(symbol: service.symbol, color: service.color, size: 24)
                Text(service.name)
                    .font(.system(size: Self.nameFontSize))
                    .lineLimit(1)
                Spacer(minLength: 16)
                Text(service.displayHost)
                    .font(.system(size: Self.hostFontSize, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                StatusDot(status: status)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6).fill(isHovering ? Color.primary.opacity(0.08) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}

private struct MenuActionRow: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6).fill(isHovering ? Color.primary.opacity(0.08) : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}
