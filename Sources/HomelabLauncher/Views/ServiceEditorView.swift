import AppKit
import SwiftUI

struct ServiceEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @ViewState private var draft: Service
    private let isNew: Bool

    init(target: EditorTarget) {
        switch target {
        case .new:
            _draft = ViewState(wrappedValue: .blank())
            isNew = true
        case .edit(let service):
            _draft = ViewState(wrappedValue: service)
            isNew = false
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ServiceIcon(symbol: draft.symbol, color: draft.color, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(draft.name.isEmpty ? tr("New Service", "Nowa usługa") : draft.name)
                        .font(.headline)
                    Text(draft.url?.absoluteString ?? tr("Enter an IP address or URL", "Podaj adres IP lub URL"))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Form {
                Section {
                    TextField(tr("Name", "Nazwa"), text: $draft.name, prompt: Text(tr("e.g. Example", "np. Example")))
                    TextField(tr("Address", "Adres"), text: $draft.address, prompt: Text(tr("192.168.1.1:1234 or https://…", "192.168.1.1:1234 lub https://…")))
                    Picker(tr("Check", "Sprawdzanie"), selection: $draft.checkMethod) {
                        ForEach(CheckMethod.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    CategoryField(category: $draft.category, existing: model.store.categories)
                } footer: {
                    if !draft.address.isEmpty && draft.url == nil {
                        Text(tr("Invalid address.", "Nieprawidłowy adres.")).foregroundStyle(.red)
                    } else if ServiceAddress.removingCredentials(draft.address) != draft.address {
                        Text(tr(
                            "The password will be removed from the address, because it would be saved in plain text. Sign in after opening the panel.",
                            "Hasło zostanie usunięte z adresu, bo byłoby zapisane jawnym tekstem. Zaloguj się po otwarciu panelu."))
                        .foregroundStyle(.orange)
                    } else if draft.checkMethod == .tcp, let host = draft.host, let port = draft.port {
                        Text(tr("TCP connection to \(host):\(String(port)).", "Połączenie TCP z \(host):\(String(port))."))
                    }
                }

                Section(tr("Color", "Kolor")) {
                    ColorPickerRow(selection: $draft.color)
                }

                Section(tr("Icon", "Ikona")) {
                    SymbolPicker(selection: $draft.symbol, tint: draft.color)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if !isNew {
                    Button(tr("Delete…", "Usuń…"), role: .destructive) {
                        dismiss()
                        model.confirmDelete(draft)
                    }
                }
                Spacer()
                Button(tr("Cancel", "Anuluj"), role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? tr("Add", "Dodaj") : tr("Save", "Zapisz")) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.isValid)
            }
            .padding(16)
        }
        .frame(width: 480, height: 640)
    }

    private func save() {
        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
        draft.address = ServiceAddress.removingCredentials(draft.address.trimmingCharacters(in: .whitespaces))
        draft.category = draft.category.trimmingCharacters(in: .whitespaces)
        if draft.category.isEmpty { draft.category = tr("Other", "Inne") }

        if isNew {
            model.store.add(draft)
        } else {
            model.store.update(draft)
        }
        dismiss()
    }
}

private struct CategoryField: View {
    @Binding var category: String
    let existing: [String]

    private static var suggestions: [String] {
        Localizer.shared.language == .polish
            ? ["Sieć", "Media", "Serwery", "Smart Home", "Narzędzia", "Inne"]
            : ["Network", "Media", "Servers", "Smart Home", "Tools", "Other"]
    }

    private var options: [String] {
        Array(Set(existing + Self.suggestions))
            .sorted { $0.compare($1, locale: Locale(identifier: "pl_PL")) == .orderedAscending }
    }

    var body: some View {
        HStack {
            TextField(tr("Category", "Kategoria"), text: $category, prompt: Text(tr("e.g. Network", "np. Sieć")))
            Menu {
                ForEach(options, id: \.self) { option in
                    Button(option) { category = option }
                }
            } label: {
                Image(systemName: "chevron.up.chevron.down")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(tr("Choose an existing category", "Wybierz istniejącą kategorię"))
        }
    }
}

private struct ColorPickerRow: View {
    @Binding var selection: ServiceColor

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ServiceColor.allCases) { color in
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(color.background)
                        .overlay(Circle().fill(color.tint).padding(6))
                        .overlay(
                            Circle().strokeBorder(selection == color ? Color.accentColor : .clear, lineWidth: 2)
                        )
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .help(color.label)
                .accessibilityLabel(color.label)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SymbolPicker: View {
    @Binding var selection: String
    let tint: ServiceColor
    @ViewState private var custom = ""

    private static let candidates = [
        "server.rack", "cpu", "memorychip", "internaldrive", "externaldrive",
        "externaldrive.connected.to.line.below", "cylinder.split.1x2", "shippingbox", "cube",
        "square.stack.3d.up", "lock.shield", "shield.lefthalf.filled", "network", "globe",
        "wifi.router", "antenna.radiowaves.left.and.right", "point.3.connected.trianglepath.dotted",
        "film", "tv", "play.rectangle", "music.note", "photo.on.rectangle", "books.vertical",
        "house", "lightbulb", "thermometer.medium", "video.doorbell", "camera", "printer",
        "gamecontroller", "terminal", "chart.bar", "gauge.with.dots.needle.33percent", "bell",
        "envelope", "key", "cloud", "arrow.down.circle", "folder", "doc.text",
        "wrench.and.screwdriver", "gearshape",
    ]

    private static let symbols = candidates.filter {
        NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil
    }

    private let columns = Array(repeating: GridItem(.fixed(34), spacing: 6), count: 10)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
                ForEach(Self.symbols, id: \.self) { symbol in
                    Button {
                        selection = symbol
                    } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 15))
                            .frame(width: 34, height: 34)
                            .foregroundStyle(selection == symbol ? tint.tint : .secondary)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selection == symbol ? tint.background : .clear)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(symbol)
                }
            }

            HStack {
                TextField(tr("Other symbol", "Inny symbol"), text: $custom, prompt: Text(tr("name from the SF Symbols app", "nazwa z aplikacji SF Symbols")))
                    .onSubmit(applyCustom)
                Button(tr("Use", "Użyj"), action: applyCustom)
                    .disabled(!isValidSymbol(custom))
            }
        }
    }

    private func applyCustom() {
        let name = custom.trimmingCharacters(in: .whitespaces)
        if isValidSymbol(name) { selection = name }
    }

    private func isValidSymbol(_ name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespaces)
        return !name.isEmpty && NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    }
}
