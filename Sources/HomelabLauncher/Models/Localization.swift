import Foundation
import Observation

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case polish = "pl"

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .english: "English"
        case .polish: "Polski"
        }
    }
}

@Observable
final class Localizer: @unchecked Sendable {
    static let shared = Localizer()

    var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: SettingsKey.language)
            applyToSystemMenus()
        }
    }

    func applyToSystemMenus() {
        UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
    }

    private init() {
        language = UserDefaults.standard.string(forKey: SettingsKey.language)
            .flatMap(AppLanguage.init(rawValue:)) ?? .english
    }
}

func tr(_ english: String, _ polish: String) -> String {
    Localizer.shared.language == .polish ? polish : english
}
