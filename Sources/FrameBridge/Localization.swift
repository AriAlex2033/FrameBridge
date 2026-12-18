import Combine
import Foundation
import os

enum AppLanguage: String, CaseIterable {
    case system, simplified = "zh-Hans", traditional = "zh-Hant"
    case english = "en", japanese = "ja", korean = "ko"
    case french = "fr", spanish = "es", german = "de"
    case brazilianPortuguese = "pt-BR", italian = "it"

    var title: String {
        switch self {
        case .system: return L10n.text("跟随系统")
        case .simplified: return "简体中文"
        case .traditional: return "繁體中文"
        case .english: return "English"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .french: return "Français"
        case .spanish: return "Español"
        case .german: return "Deutsch"
        case .brazilianPortuguese: return "Português (Brasil)"
        case .italian: return "Italiano"
        }
    }

    func resolved(_ preferences: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        for identifier in preferences {
            let language = Locale.Language(identifier: identifier)
            switch language.languageCode?.identifier {
            case "zh": return language.script?.identifier == "Hant" ? .traditional : .simplified
            case "en": return .english
            case "ja": return .japanese
            case "ko": return .korean
            case "fr": return .french
            case "es": return .spanish
            case "de": return .german
            case "pt": return .brazilianPortuguese
            case "it": return .italian
            default: continue
            }
        }
        return .english
    }

    // Simplified Chinese is the key. Columns follow this fixed order in every table.
    fileprivate var column: Int? {
        switch self {
        case .english: return 0
        case .traditional: return 1
        case .japanese: return 2
        case .korean: return 3
        case .french: return 4
        case .spanish: return 5
        case .german: return 6
        case .brazilianPortuguese: return 7
        case .italian: return 8
        case .simplified, .system: return nil
        }
    }

    static let key = "uiLanguage"
    static func stored(in defaults: UserDefaults) -> Self {
        AppLanguage(rawValue: defaults.string(forKey: key) ?? "") ?? .system
    }
}

extension Notification.Name {
    static let uiLanguageChanged = Notification.Name("FrameBridge.uiLanguageChanged")
}

@MainActor final class LanguageSettings: ObservableObject {
    static let shared = LanguageSettings()
    private let defaults: UserDefaults
    private var localeChanges: AnyCancellable?
    @Published var selection: AppLanguage {
        didSet {
            guard selection != oldValue else { return }
            defaults.set(selection.rawValue, forKey: AppLanguage.key)
            update()
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        selection = .stored(in: defaults)
        L10n.use(selection.resolved())
        localeChanges = NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)
            .receive(on: RunLoop.main).sink { [weak self] _ in
                guard let self, self.selection == .system else { return }
                self.objectWillChange.send()
                self.update()
            }
    }

    private func update() {
        L10n.use(selection.resolved())
        NotificationCenter.default.post(name: .uiLanguageChanged, object: self)
    }
}

enum L10n {
    private static let active = OSAllocatedUnfairLock(initialState: AppLanguage.stored(in: .standard).resolved())
    static var current: AppLanguage { active.withLock { $0 } }
    fileprivate static func use(_ language: AppLanguage) { active.withLock { $0 = language } }

    static func text(_ key: String, _ arguments: String...) -> String {
        var result = key
        if let index = current.column, let row = panelStrings[key] ?? statusStrings[key] ?? colorStrings[key],
           row.indices.contains(index) { result = row[index] }
        guard !arguments.isEmpty else { return result }
        // Substitute literal values once. Display names and error strings may contain '%'.
        let pieces = result.components(separatedBy: "%@")
        guard pieces.count == arguments.count + 1 else { return result }
        return zip(arguments, pieces.dropFirst()).reduce(pieces[0]) { $0 + $1.0 + $1.1 }
    }
}
