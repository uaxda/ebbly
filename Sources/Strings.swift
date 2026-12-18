import SwiftUI

/// UI language. `system` picks Turkish or English from the first preferred macOS language.
enum Language: String, CaseIterable, Identifiable {
    case system, tr, en
    var id: String { rawValue }

    /// Shown in its own language so it can be found even from the wrong UI language.
    var nativeName: String {
        switch self {
        case .system: ""
        case .tr: "Türkçe"
        case .en: "English"
        }
    }

    static var systemResolved: Language {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("tr") ? .tr : .en
    }

    var resolved: Language { self == .system ? Language.systemResolved : self }
}

struct Strings {
    let lang: Language

    init(_ setting: Language) { lang = setting.resolved }

    private func t(_ tr: String, _ en: String) -> String { lang == .tr ? tr : en }

    var locale: Locale { Locale(identifier: lang == .tr ? "tr_TR" : "en_US") }

    // Header
    func subtitle(apps: Int, free: String) -> String {
        t("\(apps) uygulama açık · \(free) boş", "\(apps) \(apps == 1 ? "app" : "apps") open · \(free) free")
    }
    func memoryHelp(used: String, total: String) -> String {
        t("Kullanılan bellek: \(used) / \(total)", "Memory used: \(used) / \(total)")
    }
    func percent(_ n: Int) -> String { t("%\(n)", "\(n)%") }
    var memoryWord: String { t("bellek", "memory") }

    // Quick quit
    var quickQuit: String { t("Hızlı kapat", "Quick quit") }
    var exceptLocked: String { t("Kilitliler hariç", "Except locked") }
    var windowless: String { t("Penceresiz", "No windows") }
    var windowlessHelp: String {
        t("Penceresi kapalı ama arka planda açık kalan uygulamalar", "Apps still running with no open windows")
    }
    func groupHelp(_ title: String) -> String { t("\(title) grubundaki uygulamalar", "Apps in \(title)") }
    var tileEmpty: String { t("Boş", "None") }
    var allLocked: String { t("Hepsi kilitli", "All locked") }
    func tileCount(_ n: Int, _ memory: String) -> String { t("\(n) uyg · \(memory)", "\(n) \(n == 1 ? "app" : "apps") · \(memory)") }
    var quitPrefix: String { t("Kapat: ", "Quit: ") }

    // List
    var openApps: String { t("Açık uygulamalar", "Open apps") }
    var byGroup: String { t("Gruba göre", "By group") }
    var byMemory: String { t("Belleğe göre", "By memory") }
    var quittingNow: String { t("Kapanıyor…", "Quitting…") }
    var noWindow: String { t("Pencere yok", "No window") }
    var select: String { t("Seç", "Select") }
    var lockedHelp: String { t("Kilitli: toplu kapatmalar bunu kapatmaz", "Locked: bulk quits skip this app") }
    var lock: String { t("Kilitle", "Lock") }
    var unlock: String { t("Kilidi aç", "Unlock") }
    var quit: String { t("Kapat", "Quit") }
    var forceQuit: String { t("Zorla kapat", "Force quit") }
    var bringToFront: String { t("Öne getir", "Bring to front") }
    var emptyTitle: String { t("Açık uygulama yok", "No open apps") }
    var emptySubtitle: String { t("Her şey toparlanmış.", "All tidied up.") }

    // Footer
    var settings: String { t("Ayarlar", "Settings") }
    var language: String { t("Dil", "Language") }
    var systemLanguage: String {
        t("Sistem (\(Language.systemResolved.nativeName))", "System (\(Language.systemResolved.nativeName))")
    }
    var launchAtLogin: String { t("Girişte başlat", "Launch at login") }
    var quitEbbly: String { t("Ebbly'den çık", "Quit Ebbly") }
    func selected(_ n: Int) -> String { t("Seçilenler (\(n))", "Selected (\(n))") }
    func confirmAll(_ n: Int) -> String { t("Emin misiniz? \(n) uygulama", "Sure? \(n) \(n == 1 ? "app" : "apps")") }
    var quitAll: String { t("Tümünü kapat", "Quit all") }
    var quitAllHelp: String { t("Kilitli uygulamalar hariç hepsini kapatır", "Quits everything except locked apps") }
    func loginError(_ message: String) -> String {
        t("Girişte başlatma ayarlanamadı: \(message)", "Couldn't change launch at login: \(message)")
    }

    func title(_ category: AutoCategory) -> String {
        switch category {
        case .development: t("Geliştirme", "Development")
        case .browser: t("Tarayıcı", "Browsers")
        case .communication: t("İletişim", "Communication")
        case .office: t("Ofis", "Office")
        case .media: t("Medya", "Media")
        case .utilities: t("Araçlar", "Utilities")
        case .other: t("Diğer", "Other")
        }
    }
}

private struct StringsKey: EnvironmentKey {
    static let defaultValue = Strings(.system)
}

extension EnvironmentValues {
    var strings: Strings {
        get { self[StringsKey.self] }
        set { self[StringsKey.self] = newValue }
    }
}
