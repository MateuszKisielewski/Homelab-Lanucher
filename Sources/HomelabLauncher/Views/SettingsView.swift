import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(SettingsKey.checkInterval) private var checkInterval: Double = 30
    @AppStorage(SettingsKey.checkTimeout) private var checkTimeout: Double = 4
    @AppStorage(SettingsKey.showMenuBarExtra) private var showMenuBarExtra = true

    private var language: Binding<AppLanguage> {
        Binding(
            get: { Localizer.shared.language },
            set: { Localizer.shared.language = $0 }
        )
    }

    var body: some View {
        Form {
            Section {
                Picker(tr("Language", "Język"), selection: language) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.nativeName).tag(option)
                    }
                }
                AppearancePicker(style: .segmented)
            } header: {
                Text(tr("General", "Ogólne"))
            } footer: {
                Text(tr(
                    "System menus such as Edit and Window switch language after you restart the app. “System” theme follows System Settings → Appearance.",
                    "Menu systemowe, np. Edycja i Okno, zmienią język po ponownym uruchomieniu aplikacji. Motyw „Systemowy” podąża za Ustawieniami systemowymi → Wygląd."
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section(tr("Availability Checks", "Sprawdzanie dostępności")) {
                Picker(tr("Check every", "Co ile sprawdzać"), selection: $checkInterval) {
                    Text("15 s").tag(15.0)
                    Text("30 s").tag(30.0)
                    Text("1 min").tag(60.0)
                    Text("2 min").tag(120.0)
                    Text("5 min").tag(300.0)
                }
                Picker(tr("Response timeout", "Limit czasu odpowiedzi"), selection: $checkTimeout) {
                    Text("2 s").tag(2.0)
                    Text("4 s").tag(4.0)
                    Text("8 s").tag(8.0)
                }
                LabeledContent(tr("Last check", "Ostatnie sprawdzenie")) {
                    if let date = model.monitor.lastCheck {
                        Text(date, format: .dateTime.hour().minute().second())
                    } else {
                        Text("—")
                    }
                }
            }

            Section {
                Toggle(tr("Show icon in menu bar", "Pokazuj ikonę na pasku menu"), isOn: $showMenuBarExtra)
            } header: {
                Text(tr("Menu Bar", "Pasek menu"))
            } footer: {
                Text(tr(
                    "When the icon is on, closing the window hides the app from the Dock and it keeps running in the background. ⌘Q or “Quit” in the menu bar quits it completely.",
                    "Gdy ikona jest włączona, zamknięcie okna chowa aplikację z Docka, a ona działa dalej w tle. ⌘Q lub „Zakończ” na pasku menu wyłącza ją całkowicie."
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section(tr("Panels", "Panele")) {
                LabeledContent(tr("Logins, cookies and trusted certificates", "Logowania, ciasteczka i zaufane certyfikaty")) {
                    Button(tr("Clear…", "Wyczyść…")) { model.browser.confirmClearWebsiteData() }
                }
            }

            Section {
                LabeledContent(tr("Export", "Eksport")) {
                    Button(tr("Export to JSON…", "Eksportuj do JSON…")) { model.exportServices() }
                }
                LabeledContent(tr("Import", "Import")) {
                    Button(tr("Import from JSON…", "Importuj z JSON…")) { model.importServices() }
                }
                LabeledContent(tr("Example data", "Dane przykładowe")) {
                    Button(tr("Restore…", "Przywróć…")) { model.confirmResetToSamples() }
                }
            } header: {
                Text(tr("Data", "Dane"))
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
