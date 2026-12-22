import SwiftUI

struct TabBar: View {
    let browser: BrowserModel

    private let spacing: CGFloat = 4
    private let newTabWidth: CGFloat = 28

    var body: some View {
        GeometryReader { geometry in
            let available = geometry.size.width - 20 - newTabWidth - spacing
            let width = tabWidth(available: available)

            HStack(spacing: spacing) {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(spacing: spacing) {
                            ForEach(browser.tabs) { tab in
                                TabItem(browser: browser, tab: tab, isSelected: tab.id == browser.selectedID)
                                    .frame(width: width)
                                    .id(tab.id)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .frame(width: min(available, totalWidth(tab: width)))
                    .onChange(of: browser.selectedID) { _, id in
                        withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                    }
                }

                NewTabButton { browser.newHomeTab() }
                    .frame(width: newTabWidth)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 38)
        .background(Theme.windowBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.tileBorder).frame(height: 1)
        }
    }

    private func tabWidth(available: CGFloat) -> CGFloat {
        let count = CGFloat(browser.tabs.count)
        return min(max((available - spacing * (count - 1)) / count, 110), 220)
    }

    private func totalWidth(tab width: CGFloat) -> CGFloat {
        let count = CGFloat(browser.tabs.count)
        return max(0, width * count + spacing * (count - 1))
    }
}

private struct TabItem: View {
    let browser: BrowserModel
    let tab: BrowserTab
    let isSelected: Bool
    @ViewState private var isHovering = false

    private var canClose: Bool { !browser.isShowingOnlyHome }

    var body: some View {
        HStack(spacing: 7) {
            icon.frame(width: 18, height: 18)

            Text(tab.title)
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            if canClose && (isHovering || isSelected) {
                CloseTabButton { browser.close(tab) }
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 6)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Theme.tabSelected : (isHovering ? Theme.field : .clear))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isSelected ? Theme.tileBorder : .clear, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onTapGesture { browser.select(tab) }
        .onHover { isHovering = $0 }
        .help(tab.url?.absoluteString ?? tab.title)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { browser.select(tab) }
        .contextMenu {
            if !tab.isHome {
                Button(tr("Reload", "Odśwież")) { tab.reload() }
                Button(tr("Copy Address", "Kopiuj adres")) { tab.copyAddress() }
                Button(tr("Open in Browser", "Otwórz w przeglądarce")) { tab.openExternally() }
                Divider()
            }
            Button(tr("Close Tab", "Zamknij kartę")) { browser.close(tab) }
            Button(tr("Close Other Tabs", "Zamknij pozostałe karty")) { browser.closeOthers(than: tab) }
                .disabled(browser.tabs.count < 2)
        }
    }

    @ViewBuilder
    private var icon: some View {
        if tab.isLoading {
            ProgressView().controlSize(.mini)
        } else if let icon = tab.icon {
            ServiceIcon(symbol: icon.symbol, color: icon.color, size: 18)
        } else {
            Image(systemName: tab.isHome ? "square.grid.2x2" : "globe")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct CloseTabButton: View {
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 16, height: 16)
                .background(
                    RoundedRectangle(cornerRadius: 4).fill(isHovering ? Color.primary.opacity(0.12) : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(tr("Close tab (⌘W)", "Zamknij kartę (⌘W)"))
        .accessibilityLabel(tr("Close Tab", "Zamknij kartę"))
    }
}

private struct NewTabButton: View {
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(isHovering ? Theme.field : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(tr("New tab (⌘T)", "Nowa karta (⌘T)"))
        .accessibilityLabel(tr("New Tab", "Nowa karta"))
    }
}
