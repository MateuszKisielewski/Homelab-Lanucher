import SwiftUI

struct SearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            TextField(tr("Search services…", "Szukaj usługi…"), text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused(isFocused)
                .onExitCommand { text = "" }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.field))
    }
}

struct CategoryFilterBar: View {
    let categories: [String]
    @Binding var selection: String?

    var body: some View {
        HStack(spacing: 4) {
            FilterChip(title: tr("All", "Wszystkie"), isSelected: selection == nil) { selection = nil }
            ForEach(categories, id: \.self) { category in
                FilterChip(title: category, isSelected: selection == category) {
                    selection = category
                }
            }
        }
        .fixedSize()
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    @ViewState private var isHovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(isSelected ? Theme.filterSelectedText : (isHovering ? .primary : .secondary))
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Theme.filterSelectedBackground
                                         : (isHovering ? Theme.field : .clear))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}
