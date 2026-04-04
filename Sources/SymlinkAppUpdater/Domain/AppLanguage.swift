import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case chinese = "zh-Hans"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .english: "English"
        case .chinese: "简体中文"
        }
    }
    
    var locale: Locale {
        Locale(identifier: rawValue)
    }
}
