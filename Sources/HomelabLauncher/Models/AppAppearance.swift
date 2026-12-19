import AppKit
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: tr("System", "Systemowy")
        case .light: tr("Light", "Jasny")
        case .dark: tr("Dark", "Ciemny")
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    private var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    static var current: AppAppearance {
        get {
            UserDefaults.standard.string(forKey: SettingsKey.appearance)
                .flatMap(AppAppearance.init(rawValue:)) ?? .system
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: SettingsKey.appearance)
            newValue.apply()
        }
    }

    func apply() {
        NSApp.appearance = nsAppearance
    }

    static func applyCurrent() {
        current.apply()
    }
}

struct AppearancePicker<Style: PickerStyle>: View {
    @AppStorage(SettingsKey.appearance) private var appearance: AppAppearance = .system
    var title: String?
    let style: Style

    var body: some View {
        Picker(title ?? tr("Theme", "Motyw"), selection: Binding(
            get: { appearance },
            set: { AppAppearance.current = $0 }
        )) {
            ForEach(AppAppearance.allCases) { option in
                Label(option.label, systemImage: option.symbol).tag(option)
            }
        }
        .pickerStyle(style)
    }
}
