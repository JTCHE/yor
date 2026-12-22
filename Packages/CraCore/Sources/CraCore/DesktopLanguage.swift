import Foundation

/// The languages a Windows or Linux computer is set to, most wanted first, as `L10nLaunch` takes them: swift-corelibs-
/// foundation's `Locale.preferredLanguages` knows neither system's own list.
public enum DesktopLanguage {
    /// Linux, as gettext reads the environment: LC_ALL, else LC_MESSAGES, else LANG says the language, and LANGUAGE
    /// (a list, "fr:en") goes first unless that is "C", a program run in plain English.
    public static func linux(_ environment: [String: String]) -> [String] {
        func value(_ name: String) -> String? { environment[name].flatMap { $0.isEmpty ? nil : $0 } }
        guard let locale = value("LC_ALL") ?? value("LC_MESSAGES") ?? value("LANG"), let own = tag(locale) else { return [] }
        let list = (value("LANGUAGE") ?? "").split(separator: ":").compactMap { tag(String($0)) }
        return (list + [own]).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    /// "fr_FR.UTF-8@euro" as "fr-FR"; nil for "C" and "POSIX".
    static func tag(_ locale: String) -> String? {
        let name = locale.prefix { $0 != "." && $0 != "@" }
        return name.isEmpty || name == "C" || name == "POSIX" ? nil : name.replacingOccurrences(of: "_", with: "-")
    }

    /// Windows' list as GetUserPreferredUILanguages fills it: each name ended by a zero, one more at the end.
    public static func windows(_ names: [UInt16]) -> [String] {
        var out: [String] = []
        for name in names.split(separator: 0, omittingEmptySubsequences: false) {
            if name.isEmpty { break }
            out.append(String(decoding: name, as: UTF16.self))
        }
        return out
    }

    /// The locale of Chromium's own text (page dialogs, print, permissions), so that the two speak one language: `own`, Cra's
    /// (`L10n.language`), in the person's variety of it when the list has one. Where Cra has no translation it is the computer's
    /// first that Chromium speaks, as on the Mac (`ChromiumLocale`). `asked` is CRA_L10N_LANGUAGE's; `paks` the names in `locales`.
    /// Nil: Chromium's own choice.
    public static func chromium(own: String, preferred: [String], asked: String?, paks: [String]) -> String? {
        let available = paks.filter { $0.hasSuffix(".pak") }.map { String($0.dropLast(4)) }
        guard !available.isEmpty else { return nil }
        func base(_ tag: String) -> Substring { tag.prefix { $0 != "-" && $0 != "_" } }
        if let asked, base(asked) == base(own) { return ChromiumLocale.pick(available: available, preferredLanguages: [asked]) }
        let spoken = preferred.filter { base($0).lowercased() == base(own).lowercased() }
        if own == "en" || own == L10nCatalog.pseudoLanguage, spoken.isEmpty {
            return ChromiumLocale.pick(available: available, preferredLanguages: preferred)
        }
        return ChromiumLocale.pick(available: available, preferredLanguages: spoken + [own])
    }

    /// A formatter for dates among Cra's own text: in the text's language, with the computer's own region when it speaks it.
    static func dates() -> DateFormatter {
        let formatter = DateFormatter(), language = L10n.language
        if language != "en", language != L10nCatalog.pseudoLanguage, Locale.current.identifier.prefix(2) != language.prefix(2) {
            formatter.locale = Locale(identifier: language)
        }
        return formatter
    }

    public enum Age: String, Sendable { case second, minute, hour, day, week, month, year }

    /// "2 minutes ago", counted in Cra's language.
    static func ago(_ n: Int, _ unit: Age) -> String {
        switch unit {
        case .second: L10n.plural("%lld seconds ago", one: "%lld second ago", n)
        case .minute: L10n.plural("%lld minutes ago", one: "%lld minute ago", n)
        case .hour: L10n.plural("%lld hours ago", one: "%lld hour ago", n)
        case .day: L10n.plural("%lld days ago", one: "%lld day ago", n)
        case .week: L10n.plural("%lld weeks ago", one: "%lld week ago", n)
        case .month: L10n.plural("%lld months ago", one: "%lld month ago", n)
        case .year: L10n.plural("%lld years ago", one: "%lld year ago", n)
        }
    }

    /// The one before this ("yesterday"), for the units a language has a word for.
    static func last(_ unit: Age) -> String? {
        switch unit {
        case .second, .minute, .hour: nil
        case .day: L10n.tr("yesterday")
        case .week: L10n.tr("last week")
        case .month: L10n.tr("last month")
        case .year: L10n.tr("last year")
        }
    }

    /// A download's line (DownloadRow, which writes its sizes and "from" in English on every system) in Cra's language:
    /// "4.7/24.0 MB" is "4,7/24,0 Mo" in French.
    public static func line(_ english: String, in catalog: L10nCatalog = L10n.catalog) -> String {
        guard catalog.language != "en" else { return english }
        var line = english
        for (unit, own) in [L10n.key("KB"), L10n.key("MB"), L10n.key("GB"), L10n.key("TB")].map({ ($0, catalog.lookup($0)) }) where own != unit {
            line = line.replacingOccurrences(of: "(?<=[0-9]) \(unit)\\b", with: "\u{00a0}\(own)", options: .regularExpression)
        }
        let point = Locale(identifier: catalog.language).decimalSeparator ?? "."
        guard point != "." else { return line }
        // Sizes alone have a point between two digits before a unit or a stroke.
        return line.replacingOccurrences(of: "(?<=[0-9])\\.(?=[0-9](/|[ \u{00a0}]\\p{L}{2}))", with: point, options: .regularExpression)
    }

    /// "PDF from example.com" (DownloadRow.libraryDetail), its kind already translated.
    public static func origin(_ detail: String) -> String {
        guard L10n.language != "en", let from = detail.range(of: " from ", options: .backwards) else { return detail }
        return L10n.tr("\(String(detail[..<from.lowerBound])) from \(String(detail[from.upperBound...]))")
    }
}
