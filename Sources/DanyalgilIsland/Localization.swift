import Foundation

enum AppLanguage: String, CaseIterable {
    case automatic
    case english = "en"
    case portuguese = "pt"
}

enum L10n {
    static var selectedLanguage: AppLanguage {
        #if DEBUG
        if let forced = ProcessInfo.processInfo.environment["DANYALGIL_SCREENSHOT_LANGUAGE"],
           let language = AppLanguage(rawValue: forced) {
            return language
        }
        #endif
        return AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "automatic") ?? .automatic
    }

    static func setLanguage(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: "appLanguage")
    }

    private static var resourceContainer: Bundle {
        let packagedLanguages = Set(Bundle.main.localizations)
        if packagedLanguages.contains("en") || packagedLanguages.contains("pt") {
            return .main
        }
        return .module
    }

    private static var languageCode: String {
        switch selectedLanguage {
        case .english: return "en"
        case .portuguese: return "pt"
        case .automatic:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("pt") ? "pt" : "en"
        }
    }

    private static var localizationBundle: Bundle {
        guard let path = resourceContainer.path(forResource: languageCode, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else { return resourceContainer }
        return bundle
    }

    static func text(_ key: String) -> String {
        NSLocalizedString(key, bundle: localizationBundle, value: key, comment: "")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale.current, arguments: arguments)
    }
}
