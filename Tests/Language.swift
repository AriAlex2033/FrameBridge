import Combine
import Foundation

@main struct LanguageTests {
    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    // Throw so the private preferences suite is removed even on a failed check.
    private static func check(_ passed: Bool, _ message: String, line: Int = #line) throws {
        guard passed else { throw Failure(description: "Language.swift:\(line) \(message)") }
    }

    private static func matching() throws {
        let examples: [([String], AppLanguage)] = [
            (["zh-Hant-HK"], .traditional), (["zh-TW"], .traditional),
            (["zh-Hans-SG"], .simplified), (["zh-CN"], .simplified),
            (["en-GB"], .english), (["ja-JP"], .japanese), (["ko-KR"], .korean),
            (["fr-FR", "ko-KR", "zh-TW"], .french),
            (["nl-NL", "fr-CA"], .french), (["es-MX", "fr"], .spanish),
            (["zh-TW", "zh-Hans-CN", "en-US"], .traditional),
            (["de-DE", "ja", "en"], .german), (["en", "ja"], .english),
            (["pt-BR"], .brazilianPortuguese), (["pt-PT", "en"], .brazilianPortuguese),
            (["it-CH"], .italian), (["nl", "fi"], .english), ([], .english)
        ]
        for (preferences, expected) in examples {
            try check(AppLanguage.system.resolved(preferences) == expected, "Failed to resolve \(preferences)")
        }
        for language in AppLanguage.allCases where language != .system {
            try check(language.resolved(["ja", "zh-Hans"]) == language, "Override ignored for \(language)")
            try check(AppLanguage.system.resolved([language.rawValue]) == language, "Unrecognized \(language)")
        }
    }

    private static func bundleResources() throws {
        let languages = AppLanguage.allCases.filter { $0 != .system }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Info.plist"))
        let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let locales = info?["CFBundleLocalizations"] as? [String] ?? []
        try check(Set(locales) == Set(languages.map(\.rawValue)), "Bundle and app languages differ")
        for locale in locales {
            let url = root.appendingPathComponent("Resources/\(locale).lproj/InfoPlist.strings")
            let contents = try Data(contentsOf: url)
            let strings = try PropertyListSerialization.propertyList(from: contents, format: nil) as? [String: String]
            for key in ["CFBundleName", "CFBundleDisplayName", "NSScreenCaptureUsageDescription"] {
                try check(strings?[key]?.isEmpty == false, "Missing \(locale) translation for \(key)")
            }
        }
    }

    private static func catalog() throws -> [String: [String]] {
        let tables = [("panel", L10n.panelStrings, 53), ("status", L10n.statusStrings, 84),
                      ("color", L10n.colorStrings, 40)]
        let columns = AppLanguage.allCases.filter { $0 != .system && $0 != .simplified }.count
        var all = [String: [String]]()
        for (name, table, minimum) in tables {
            try check(table.count >= minimum, "Missing \(name) entries")
            for (key, row) in table {
                try check(all[key] == nil, "Duplicate key in \(name): \(key)")
                try check(row.count == columns, "Missing language column for \(key)")
                let parts = key.components(separatedBy: "%@").count
                for text in [key] + row {
                    try check(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty entry for \(key)")
                    try check(text.components(separatedBy: "%@").count == parts, "Placeholder mismatch for \(key)")
                    for token in ["SDI", "HDMI", "LEVEL A"] {
                        try check(!text.uppercased().contains(token), "Connector label in \(text)")
                    }
                }
                all[key] = row
            }
        }
        let menuBarKeys = [
            "等待镜像 · %@", "取消等待镜像", "取消等待扩展屏", "达芬奇切换指南",
            "切换时保留扩展屏", "切到达芬奇时保留扩展屏和窗口位置，减少外屏闪黑。鼠标和窗口仍可移入隐藏的桌面。",
            "勾选「%@」并保存。切到其他应用即释放上屏卡。",
            "可选", "暂不开启", "查看用法", "关闭后，点菜单栏图标可重新打开映桥。",
            "在达芬奇和桌面之间切换时，可保留窗口位置，减少外屏闪黑。需要时再从「…」开启。",
            "在「…」中开启「%@」，再点一次「%@」。切到达芬奇看项目画面，离开后，上屏卡空闲时会自动恢复桌面。",
            "偏好设置 › 系统 › 视频和音频I/O", "若Resolve处于空闲状态，停止从视频I/O卡输出图像",
            "本次输出 · 迟到 %@ · 丢帧 %@ · 跳过 %@", "%@（其中启动 %@）", "打开面板", "退出映桥", "全屏菜单栏", "全屏时自动隐藏",
            "此设置适用于所有显示器上的全屏窗口。将指针移到屏幕最顶边显示菜单栏，移出菜单区域后自动收起。",
            "重新载入菜单栏…", "重新载入菜单栏？",
            "如果菜单栏卡在顶部，可以重新载入。所有屏幕的菜单栏会短暂消失，打开的菜单会关闭。",
            "重新载入", "取消",
            "菜单栏已重新载入。请重新进入全屏。",
            "无法重新载入菜单栏。请稍后重试。",
            "未能更新设置。请在系统设置中检查菜单栏选项。"
        ]
        for key in menuBarKeys {
            try check(L10n.panelStrings[key] != nil, "Missing menu bar text for \(key)")
        }
        return all
    }

    @MainActor private static func switching(_ entries: [String: [String]]) throws {
        // UserDefaults.set writes to its backing suite. Isolate that round trip
        // from the app, without modifying global or standard defaults.
        let suite = "FrameBridge.LanguageTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { throw Failure(description: "No test suite") }
        defer { defaults.removePersistentDomain(forName: suite) }
        try check(AppLanguage.stored(in: defaults) == .system, "Missing selection should follow the system")
        defaults.set("unrecognized", forKey: AppLanguage.key)
        let settings = LanguageSettings(defaults: defaults)
        try check(settings.selection == .system, "Unrecognized language should follow the system")
        try check(L10n.current == AppLanguage.system.resolved(), "Initial system language")
        var updates = [AppLanguage]()
        let observer = NotificationCenter.default.publisher(for: .uiLanguageChanged).sink { change in
            if (change.object as? LanguageSettings) === settings { updates.append(L10n.current) }
        }
        defer { observer.cancel() }

        let rawStatus = "镜像 · Studio 100% %@"
        let choices: [(AppLanguage, String)] = [
            (.english, "Language"), (.traditional, "語言"), (.japanese, "言語"),
            (.korean, "언어"), (.french, "Langue"), (.spanish, "Idioma"),
            (.german, "Sprache"), (.brazilianPortuguese, "Idioma"), (.italian, "Lingua"),
            (.simplified, "语言")
        ]
        try check(Set(choices.map(\.0)) == Set(AppLanguage.allCases).subtracting([.system]), "Missing language test")
        for (index, choice) in choices.enumerated() {
            let (language, title) = choice
            settings.selection = language
            try check(L10n.current == language && L10n.text("语言") == title, "Switch to \(language)")
            try check(L10n.text("语言…") == title + "…", "Language menu item in \(language)")
            try check(L10n.text("重新载入菜单栏…").hasSuffix("…"), "Reload menu item in \(language)")
            let question = L10n.text("重新载入菜单栏？")
            try check(question.hasSuffix("?") || question.hasSuffix("？"), "Reload prompt in \(language)")
            try check(L10n.text("重新载入") != L10n.text("取消"), "Reload and cancel buttons in \(language)")
            try check(AppLanguage.system.title == L10n.text("跟随系统"), "System menu title")
            let release = L10n.text("若Resolve处于空闲状态，停止从视频I/O卡输出图像")
            let guide = L10n.text("勾选「%@」并保存。切到其他应用即释放上屏卡。", release)
            try check(guide.contains(release) && !guide.contains("%@"), "Resolve setting in \(language)")
            let step = L10n.text("在「…」中开启「%@」，再点一次「%@」。切到达芬奇看项目画面，离开后，上屏卡空闲时会自动恢复桌面。",
                                 L10n.text("切换时保留扩展屏"), L10n.text("扩展屏"))
            try check(step.contains(L10n.text("扩展屏")) && step.contains(L10n.text("切换时保留扩展屏")) && !step.contains("%@"), "Extend action in \(language)")
            for (key, row) in entries {
                let expected = language == .simplified ? key : row[index]
                try check(L10n.text(key) == expected, "Wrong \(language) lookup for \(key)")
            }
            try check(L10n.status(rawStatus) == L10n.text("镜像 · %@", "Studio 100% %@"), "Literal display name")
            try check(L10n.status("未检测到上屏卡") == L10n.text("未检测到上屏卡"), "Static status")
            try check(L10n.status("创建扩展屏失败（NSException）。") ==
                      L10n.text("创建扩展屏失败（%@）。", "NSException"), "Display error")
            try check(L10n.status("设备停止时返回 0x80000001，请刷新状态。") ==
                      L10n.text("设备停止时返回 %@，请刷新状态。", "0x80000001"), "Device error")
            try check(L10n.status("SCStreamError 100%") == "SCStreamError 100%", "System diagnostic changed")
            try check(L10n.text("驱动回读 %@ · SDR", "1080p59.94").contains("1080p59.94 · SDR"), "Signal format")
            let info = ["CFBundleShortVersionString": "1.0.7", "CFBundleVersion": "2048"]
            try check(L10n.versionLabel(info) == L10n.text("映桥") + " 1.0.7", "Visible build number")
            try check(L10n.versionLabel(["CFBundleVersion": "2048"]) ==
                      L10n.text("映桥") + " " + L10n.text("开发版"), "Build fallback")
            try check(L10n.text("%@ %@", "0.2%@", "100%") == "0.2%@ 100%", "Repeated substitution")
            settings.selection = language
            try check(updates.count == index + 1 && updates.last == language, "Language change notification")
            try check(defaults.string(forKey: AppLanguage.key) == language.rawValue, "Selection was not stored")
            let reopened = LanguageSettings(defaults: defaults)
            try check(reopened.selection == language && L10n.current == language, "Selection lost on reopening")
        }
        settings.selection = .system
        try check(AppLanguage.stored(in: defaults) == .system, "System choice was not saved")
        try check(L10n.current == AppLanguage.system.resolved(), "System language was not restored")
    }

    @MainActor static func main() throws {
        try matching()
        try bundleResources()
        let entries = try catalog()
        try switching(entries)
        print("Language checks passed (\(entries.count) messages, \(AppLanguage.allCases.count - 1) languages)")
    }
}
