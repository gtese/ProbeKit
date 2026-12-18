import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case chinese
    case english

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .chinese: "中文"
        case .english: "English"
        }
    }
}

public enum L10n {
    private static let storageKey = "MacNetworkTool.language"

    public static var language: AppLanguage {
        get {
            if let raw = UserDefaults.standard.string(forKey: storageKey),
               let saved = AppLanguage(rawValue: raw) {
                return saved
            }
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.lowercased().hasPrefix("zh") ? .chinese : .english
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
        }
    }

    public static func t(_ chinese: String, _ english: String) -> String {
        language == .chinese ? chinese : english
    }
}
