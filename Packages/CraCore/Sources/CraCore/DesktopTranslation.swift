import Foundation

/// Page translation on Windows and Linux. The Mac has Apple's translator; here it is Mozilla's Bergamot with Mozilla's models,
/// on the computer as well: a page's words never leave it. Only the models come from the network, each language when the person
/// asks for it, with its size said first. What is decided without a page or a file is here; the words are the Mac's
/// (`PageTranslation`), with the languages named in Yor's own language.
public enum DesktopTranslation {
    // MARK: The models

    public struct File: Codable, Equatable, Sendable {
        public var name: String
        /// Under the catalog's host.
        public var at: String
        public var size: Int
        public var sha256: String
        /// Its size once unpacked, in memory.
        public var unpacked: Int
        public init(name: String, at: String, size: Int, sha256: String, unpacked: Int) { (self.name, self.at, self.size, self.sha256, self.unpacked) = (name, at, size, sha256, unpacked) }
        /// A name in the model's own folder, and nowhere else.
        public var isSafe: Bool { !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || ".-_".contains($0)) } && !name.hasPrefix(".") }
    }

    /// From one language to another, one way.
    public struct Model: Codable, Equatable, Sendable {
        public var from: String
        public var to: String
        public var version: String
        /// By what it is: model, lex, and vocab or srcvocab with trgvocab.
        public var files: [String: File]
        public init(from: String, to: String, version: String, files: [String: File]) { (self.from, self.to, self.version, self.files) = (from, to, version, files) }
        /// Its folder's name, and what says which it is.
        public var id: String { "\(from)-\(to)" }
        public var size: Int { files.values.reduce(0) { $0 + $1.size } }
        public var isSafe: Bool {
            [from, to].allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") } } && !files.isEmpty && files.values.allSatisfy(\.isSafe)
        }
    }

    /// resources/translation/models.json (scripts/translation-models.py).
    public struct Catalog: Codable, Equatable, Sendable {
        public var host: String
        public var models: [Model]
        public init(host: String, models: [Model]) { (self.host, self.models) = (host, models) }
        public static let none = Catalog(host: "", models: [])

        /// The models a translation goes through: one, or two through English, which every other has a model for.
        public func route(from: String, to: String) -> [Model]? {
            guard from != to else { return nil }
            func model(_ a: String, _ b: String) -> Model? { models.first { $0.from == a && $0.to == b } }
            if let direct = model(from, to) { return [direct] }
            guard from != "en", to != "en", let first = model(from, "en"), let second = model("en", to) else { return nil }
            return [first, second]
        }

        /// What a page can be translated to.
        public var targets: [String] { Set(models.map(\.to)).sorted() }
    }

    /// Chromium's name of a language, or the computer's, as the models have it; nil when it can't be told.
    public static func code(_ language: String) -> String? {
        let parts = language.lowercased().split { $0 == "-" || $0 == "_" }.map(String.init)
        guard let base = parts.first, base != "und", base != "mul", !base.isEmpty else { return nil }
        switch base {
        case "zh": return parts.contains { ["tw", "hk", "mo", "hant"].contains($0) } ? "zh-Hant" : "zh-Hans"
        case "iw": return "he"
        case "no": return "nb"
        case "fil": return "tl"
        case "in": return "id"
        default: return base
        }
    }

    public static func readsRightToLeft(_ language: String) -> Bool { ["ar", "fa", "he", "ug", "ur"].contains(language) }

    /// A language's name in Yor's own, as a sentence takes it ("anglais"); `title`: on its own, in a list.
    public static func name(_ code: String, title: Bool = false, in language: String = L10n.language) -> String {
        let locale = Locale(identifier: language == L10nCatalog.pseudoLanguage || language == "en" ? "en_US" : language)
        let name = switch code {
        case "", "und": L10n.tr("Unknown")
        case "zh-Hans": L10n.tr("Chinese (Simplified)")
        case "zh-Hant": L10n.tr("Chinese (Traditional)")
        default: locale.localizedString(forLanguageCode: code == "tl" ? "fil" : code) ?? code
        }
        return title ? name.prefix(1).uppercased() + name.dropFirst() : name
    }

    /// "37 MB", as the models' download says it: rounded up, for it is what the person agrees to.
    public static func size(_ bytes: Int) -> String { L10n.tr("\(max(1, (bytes + 999_999) / 1_000_000)) MB") }

    // MARK: What the person chose

    /// Of one profile, as Chromium keeps the Mac's.
    public struct Choices: Codable, Equatable, Sendable {
        /// Translated as they open.
        public var alwaysLanguages: [String] = []
        /// Never offered.
        public var neverLanguages: [String] = []
        public var neverSites: [String] = []
        /// The last language chosen by hand.
        public var target: String?
        public init(alwaysLanguages: [String] = [], neverLanguages: [String] = [], neverSites: [String] = [], target: String? = nil) {
            (self.alwaysLanguages, self.neverLanguages, self.neverSites, self.target) = (alwaysLanguages, neverLanguages, neverSites, target)
        }
        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            alwaysLanguages = try c.decodeIfPresent([String].self, forKey: .alwaysLanguages) ?? []
            neverLanguages = try c.decodeIfPresent([String].self, forKey: .neverLanguages) ?? []
            neverSites = try c.decodeIfPresent([String].self, forKey: .neverSites) ?? []
            target = try c.decodeIfPresent(String.self, forKey: .target)
        }

        /// One or the other, not both.
        public mutating func always(_ language: String, _ on: Bool) {
            alwaysLanguages.removeAll { $0 == language }
            guard on else { return }
            alwaysLanguages.append(language)
            neverLanguages.removeAll { $0 == language }
        }
        public mutating func never(_ language: String, _ on: Bool) {
            neverLanguages.removeAll { $0 == language }
            guard on else { return }
            neverLanguages.append(language)
            alwaysLanguages.removeAll { $0 == language }
        }
        public mutating func never(site: String, _ on: Bool) {
            neverSites.removeAll { $0 == site }
            if on { neverSites.append(site) }
        }
        /// "Reset Translated-site Prompts" (`TranslateReset`): the last language stays, which is no choice about a site or a language.
        public mutating func reset() { (alwaysLanguages, neverLanguages, neverSites) = ([], [], []) }
        public var isEmpty: Bool { alwaysLanguages.isEmpty && neverLanguages.isEmpty && neverSites.isEmpty }
    }

    /// The site "Never Translate This Site" is about.
    public static func site(_ url: String) -> String? {
        guard let parts = URL(string: url), let scheme = parts.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = parts.host?.lowercased(), !host.isEmpty else { return nil }
        return host
    }

    /// The language a page is translated to: the last one chosen, else the first the person reads that there is a model for.
    /// Never `source`.
    public static func target(source: String, reads: [String], choices: Choices, catalog: Catalog) -> String? {
        let wanted = [choices.target].compactMap { $0 } + reads.compactMap(code) + ["en"]
        return wanted.first { $0 != source && catalog.route(from: source, to: $0) != nil }
    }

    // MARK: A page

    /// What Chromium found out about a page, and what was done with it since.
    public struct Page: Equatable, Sendable {
        public enum Phase: Equatable, Sendable {
            case original
            /// Its first texts are being translated.
            case translating(to: String)
            case translated(to: String)
        }
        public var url: String
        /// As the models have it; "" when it can't be told.
        public var source: String
        /// The page asks not to be translated (`notranslate`).
        public var refuses: Bool
        public var phase = Phase.original
        public init(url: String, language: String, refuses: Bool = false) { (self.url, source, self.refuses) = (url, DesktopTranslation.code(language) ?? "", refuses) }

        public var shows: String? { if case .translated(let to) = phase { to } else { nil } }
        public var isOriginal: Bool { phase == .original }
    }

    public enum Offer: Equatable, Sendable {
        case none
        /// In the page's menu alone: the person reads this language, or doesn't want to be asked.
        case menu(to: String)
        /// The button in the bar, or the line under the address.
        case button(to: String)
        /// Translated as it opens.
        case atOnce(to: String)

        public var target: String? {
            switch self {
            case .none: nil
            case .menu(let to), .button(let to), .atOnce(let to): to
            }
        }
        public var button: Bool { switch self { case .button, .atOnce: true; default: false } }
    }

    /// `reads`: the languages the person reads, the most wanted first. `installed`: whether the models of a route are here.
    /// A language to translate at once still asks when its models aren't: nothing is downloaded that nobody agreed to.
    public static func offer(_ page: Page, reads: [String], choices: Choices, catalog: Catalog, installed: ([Model]) -> Bool) -> Offer {
        guard !page.source.isEmpty, let site = site(page.url), let to = target(source: page.source, reads: reads, choices: choices, catalog: catalog),
              let route = catalog.route(from: page.source, to: to) else { return .none }
        if page.refuses || choices.neverSites.contains(site) || choices.neverLanguages.contains(page.source) { return .menu(to: to) }
        if choices.alwaysLanguages.contains(page.source) { return installed(route) ? .atOnce(to: to) : .button(to: to) }
        return reads.compactMap(code).contains(page.source) ? .menu(to: to) : .button(to: to)
    }

    /// The Mac's words for it, its languages named in Yor's language.
    public static func words(_ page: Page, target: String) -> (prompt: String, button: String, line: String, narrow: String) {
        if page.shows != nil { return (L10n.tr("Translated from \(name(page.source))."), L10n.tr("Use Original"), L10n.tr("Translated"), L10n.tr("Translated")) }
        return (L10n.tr("Translate this page to \(name(target))?"), L10n.tr("Translate"), L10n.tr("Translation Available"), L10n.tr("Translate"))
    }
    public static func translated(to language: String) -> String { L10n.tr("Translated to \(name(language))") }
    /// Arc's error toast.
    public static var failed: String { let what = L10n.tr("translation"); return L10n.tr("Translation error (\(what))") }
    public static var noModel: String { let what = L10n.tr("unsupported language"); return L10n.tr("Translation error (\(what))") }
    public static func back(to language: String) -> String { L10n.tr("Translated back to \(name(language))") }
    public static func menuTitle(_ language: String) -> String { L10n.tr("Translate to \(name(language))") }

    /// The popover's other languages, by name.
    public static func languages(but shown: String, from source: String, catalog: Catalog) -> [(code: String, title: String)] {
        catalog.targets.filter { $0 != shown && catalog.route(from: source, to: $0) != nil }.map { ($0, name($0, title: true)) }
            .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
    }

    /// Before a download: which languages, how much, from whom, and that the page stays here.
    public static func consent(_ missing: [Model]) -> (title: String, detail: String) {
        let languages = missing.reduce(into: [String]()) { all, model in for each in [model.from, model.to] where !all.contains(each) { all.append(each) } }.map { name($0) }
        return (L10n.tr("Download \(languages.joined(separator: ", "))?"),
                L10n.tr("\(size(missing.reduce(0) { $0 + $1.size })) from Mozilla, once. Pages are then translated on this computer, and their text never leaves it."))
    }

    // MARK: Selected text

    /// `SelectionTranslation.route`, with the models' languages. `detected`: the text's language, or the page's when it is too short to tell.
    public static func selection(detected: String?, page: String?, reads: [String], choices: Choices, catalog: Catalog) -> SelectionTranslation.Route {
        guard let source = detected.flatMap(code) ?? page.flatMap(code) else { return .unknownLanguage }
        // As the Mac: into the language of the computer, whatever pages were last translated to.
        let to = reads.compactMap(code).first { language in catalog.targets.contains(language) } ?? "en"
        if source == to { return .alreadyIn(source) }
        return catalog.route(from: source, to: to) == nil ? .unknownLanguage : .translate(from: source)
    }
    public static func selectionTarget(reads: [String], catalog: Catalog) -> String { reads.compactMap(code).first { catalog.targets.contains($0) } ?? "en" }

    // MARK: How often the page is asked for more

    /// Seconds until the next look for texts that came near the screen, `quiet` seconds after the last ones: at once while there
    /// are any, then less and less often.
    public static func pause(quiet: TimeInterval) -> TimeInterval { quiet < 5 ? 0.25 : quiet < 60 ? 0.5 : 1 }
    /// The translator's page closes, with all its memory, after this long with nothing to translate.
    public static let idle: TimeInterval = 120

    /// What a frame of the page gives (desktop/ui/public/translator/page.js's `take`).
    public struct Taken: Decodable, Equatable, Sendable {
        public struct Text: Decodable, Equatable, Sendable {
            public var id: Int
            public var html: String
            public init(from decoder: any Decoder) throws {
                var c = try decoder.unkeyedContainer()
                (id, html) = (try c.decode(Int.self), try c.decode(String.self))
            }
        }
        public var u: [Text]
        public var more: Bool
        /// Given and not back yet.
        public var out: Int
    }

    // MARK: Settings

    /// Settings ▸ Privacy ▸ Translation ▸ Languages….
    public struct Settings: Encodable, Equatable, Sendable {
        public struct Row: Encodable, Equatable, Sendable {
            public var id: String
            public var title: String
            public var detail: String?
            public init(id: String, title: String, detail: String? = nil) { (self.id, self.title, self.detail) = (id, title, detail) }
        }
        /// The models here, a row for each language with English.
        public var installed: [Row]
        public var always: [Row]
        public var never: [Row]
        public var sites: [Row]
        /// To add to `always` or `never`.
        public var languages: [Row]
        public var note: String

        public init(installed: [Model], choices: Choices, catalog: Catalog) {
            let row = { (code: String) in Row(id: code, title: DesktopTranslation.name(code, title: true)) }
            let order = { (a: Row, b: Row) in a.title.localizedStandardCompare(b.title) == .orderedAscending }
            let byLanguage = Dictionary(grouping: installed) { $0.from == "en" ? $0.to : $0.from }
            self.installed = byLanguage.map { language, models in Row(id: language, title: DesktopTranslation.name(language, title: true), detail: DesktopTranslation.size(models.reduce(0) { $0 + $1.size })) }.sorted(by: order)
            always = choices.alwaysLanguages.map(row).sorted(by: order)
            never = choices.neverLanguages.map(row).sorted(by: order)
            sites = choices.neverSites.map { Row(id: $0, title: $0) }.sorted(by: order)
            languages = catalog.targets.map(row).sorted(by: order)
            note = L10n.tr("Pages are translated on this computer, with Mozilla’s translator. Their text never leaves it.")
        }
    }
}
