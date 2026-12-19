import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(SettingsKey.checkInterval) private var checkInterval: Double = 30
    @AppStorage(SettingsKey.checkTimeout) private var checkTimeout: Double = 4
    @AppStorage(SettingsKey.showMenuBarExtra) private var showMenuBarExtra = true

    var body: some View {
        Form {
            Section {
                AppearancePicker(style: .segmented)
            } header: {
                Text("Wygląd")
            } footer: {
                Text("„Systemowy” przełącza się razem z ustawieniem w Ustawieniach systemowych → Wygląd.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Sprawdzanie dostępności") {
                Picker("Co ile sprawdzać", selection: $checkInterval) {
                    Text("15 s").tag(15.0)
                    Text("30 s").tag(30.0)
                    Text("1 min").tag(60.0)
                    Text("2 min").tag(120.0)
                    Text("5 min").tag(300.0)
                }
                Picker("Limit czasu odpowiedzi", selection: $checkTimeout) {
                    Text("2 s").tag(2.0)
                    Text("4 s").tag(4.0)
                    Text("8 s").tag(8.0)
                }
                LabeledContent("Ostatnie sprawdzenie") {
                    if let date = model.monitor.lastCheck {
                        Text(date, format: .dateTime.hour().minute().second())
                    } else {
                        Text("—")
                    }
                }
            }

            Section {
                Toggle("Pokazuj ikonę na pasku menu", isOn: $showMenuBarExtra)
            } header: {
                Text("Pasek menu")
            } footer: {
                Text("Gdy ikona jest włączona, zamknięcie okna chowa aplikację z Docka, a ona działa dalej w tle. ⌘Q lub „Zakończ” na pasku menu wyłącza ją całkowicie.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Eksport") {
                    Button("Eksportuj do JSON…") { model.exportServices() }
                }
                LabeledContent("Import") {
                    Button("Importuj z JSON…") { model.importServices() }
                }
                LabeledContent("Dane przykładowe") {
                    Button("Przywróć…") { model.confirmResetToSamples() }
                }
            } header: {
                Text("Dane")
            } footer: {
                Text(ServiceStore.defaultFileURL.path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: checkInterval) { model.monitor.restart() }
        .onChange(of: showMenuBarExtra) { DockVisibility.update() }
    }
}
