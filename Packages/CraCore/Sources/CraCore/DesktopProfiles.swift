import Foundation

/// Settings ▸ Profiles on Windows and Linux: ProfilesPane's words and cards (UI/Settings/ProfilesPane.swift) as data the
/// interface draws, for the profile chosen in its list.
public enum DesktopProfiles {
    public static var intro: String { L10n.tr("Profiles help keep your data separate across Spaces — like history, logins, cookies, and extensions. You can use any Profile across one or more Spaces.") }
    public static let searchPage = "chrome://settings/searchEngines"

    /// Before a space's id, the row that says which engine it searches with.
    static let spaceEngine = "spaceEngine:"
    /// The space whose own engine a press on the row `id` takes off.
    public static func resetsEngine(_ id: String) -> UUID? { id.hasPrefix(spaceEngine) ? UUID(uuidString: String(id.dropFirst(spaceEngine.count))) : nil }

    public struct Chosen: Sendable {
        /// Nil: Default.
        public var id: UUID?
        public var engines: (choices: [DesktopSettings.Option], value: String)
        /// Its spaces that search with another engine (SpaceEngineRows, #2481).
        public var elsewhere: [SpaceSearchElsewhere]
        /// Kagi's session link.
        public var key: DesktopSettings.Key?
        /// Chromium's, in order (BrowserLanguages).
        public var languages: [String]
        public var checksSpelling: Bool
        /// A space uses it: Chromium's own settings need one to open in.
        public var hasSpace: Bool
        /// Where its downloads go now.
        public var folder: URL

        public init(id: UUID?, engines: (choices: [DesktopSettings.Option], value: String), key: DesktopSettings.Key? = nil, elsewhere: [SpaceSearchElsewhere] = [], languages: [String] = [], checksSpelling: Bool = true, hasSpace: Bool, folder: URL) {
            (self.id, self.engines, self.key, self.elsewhere, self.languages, self.checksSpelling, self.hasSpace, self.folder) = (id, engines, key, elsewhere, languages, checksSpelling, hasSpace, folder)
        }
    }

    /// Arc's five rows, in its order, with the Chromium page each opens and its tile.
    public struct DataPage: Encodable, Equatable, Sendable {
        public var title, symbol, colour, url: String
    }
    public static var dataPages: [DataPage] { [
        .init(title: L10n.tr("Privacy and Security"), symbol: "lock.fill", colour: "rgb(51 115 242)", url: "chrome://settings/privacy"),
        .init(title: L10n.tr("Passwords"), symbol: "key.fill", colour: "rgb(77 184 89)", url: "chrome://password-manager/passwords"),
        .init(title: L10n.tr("Credit Cards"), symbol: "creditcard.and.123", colour: "rgb(230 191 51)", url: "chrome://settings/payments"),
        .init(title: L10n.tr("Notifications"), symbol: "bell.fill", colour: "rgb(235 140 64)", url: "chrome://settings/content/notifications"),
        .init(title: L10n.tr("Clear Browsing Data"), symbol: "trash.fill", colour: "rgb(230 71 77)", url: BrowsingDataClear.pageURL),
    ] }

    /// The page a press on a row or button of the pane opens in the profile.
    public static func page(_ id: String) -> String? {
        switch id {
        case "searchSettings": searchPage
        case "languages": BrowserLanguages.settingsPage
        default: dataPages.first { $0.url == id }?.url
        }
    }

    public static func count(_ spaces: Int) -> String { L10n.plural("%lld Spaces", one: "%lld Space", spaces) }

    public static func sections(_ settings: AppSettings, _ chosen: Chosen) -> [DesktopSettings.Section] {
        typealias Row = DesktopSettings.Row
        typealias Option = DesktopSettings.Option
        let archive = switch settings.autoArchive(profileID: chosen.id) {
        case .after(let threshold): threshold.rawValue
        case .never: "never"
        }
        let languages = BrowserLanguages.summary(chosen.languages)
        return [
            .init(title: nil, rows: [
                Row(id: "searchEngine", title: L10n.tr("Search engine"), detail: "", value: chosen.engines.value, options: chosen.engines.choices, key: chosen.key),
            ] + chosen.elsewhere.map {
                Row(id: "\(spaceEngine)\($0.id)", title: L10n.tr("\($0.space) searches with \($0.engine)"), detail: "", value: "", button: L10n.tr("Reset"))
            } + [
                Row(id: "searchSettings", title: L10n.tr("Manage search"), detail: "", value: "", button: L10n.tr("Search Settings…")),
                Row(id: "searchSuggestions", title: L10n.tr("Include search engine suggestions"), detail: "", value: settings.searchSuggestions ? "on" : "off"),
            ]),
            .init(title: nil, rows: [
                Row(id: "autoArchive", title: L10n.tr("Archive tabs after"), detail: "", value: archive,
                    options: AutoArchiveThreshold.allCases.map { Option(value: $0.rawValue, title: $0.label) } + [Option(value: "never", title: L10n.tr("Never"), rule: true)]),
                // "——": no "New …" command.
                Row(id: "newDocuments", title: L10n.tr("New documents"), detail: "", value: settings.newDocumentApp(profileID: chosen.id)?.rawValue ?? "none",
                    options: [Option(value: "none", title: "——")] + NewDocumentApp.allCases.map { Option(value: $0.rawValue, title: $0.name) }),
                Row(id: "downloadLocation", title: L10n.tr("Download location"), detail: "", value: settings.downloadLocation(profileID: chosen.id).askWhereToSave ? "ask" : "folder",
                    options: [Option(value: "folder", title: chosen.folder.lastPathComponent), Option(value: "other", title: L10n.tr("Other…")),
                              Option(value: "ask", title: L10n.tr("Ask Where to Save Each File"), rule: true)]),
                Row(id: "languages", title: L10n.tr("Website languages"), detail: languages.isEmpty ? L10n.tr("Chromium’s default languages") : languages, value: "", button: L10n.tr("Change…"),
                    busy: chosen.hasSpace ? nil : true),
                Row(id: "spellCheck", title: L10n.tr("Check spelling while typing"), detail: L10n.tr("Underlines misspelled words in text fields, in the website languages above."),
                    value: chosen.checksSpelling ? "on" : "off", busy: chosen.hasSpace ? nil : true),
            ]),
        ]
    }

    /// `settings` with `value` in the row `id` for `profile`; nil for a row or a value there isn't, and for the rows
    /// Chromium keeps (the engine, the spelling) and a folder still to pick.
    public static func setting(_ id: String, to value: String, in settings: AppSettings, profile: UUID?, others: [UUID]) -> AppSettings? {
        var out = settings
        switch id {
        case "searchSuggestions":
            guard value == "on" || value == "off" else { return nil }
            out.searchSuggestions = value == "on"
        case "autoArchive":
            let threshold = AutoArchiveThreshold(rawValue: value)
            guard threshold != nil || value == "never" else { return nil }
            out.setAutoArchive(threshold.map(AutoArchiveChoice.after) ?? .never, profileID: profile, otherProfiles: others)
        case "newDocuments":
            let app = NewDocumentApp(rawValue: value)
            guard app != nil || value == "none" else { return nil }
            out.setNewDocumentApp(app, profileID: profile)
        case "downloadLocation":
            guard value == "folder" || value == "ask" else { return nil }
            var location = out.downloadLocation(profileID: profile)
            location.askWhereToSave = value == "ask"
            out.setDownloadLocation(location, profileID: profile)
        default: return nil
        }
        return out
    }

    /// `settings` with the profile's downloads in `folder`, `downloads` being the user's own: the save dialog starts there too (#1091).
    public static func saving(in folder: URL, downloads: URL, _ settings: AppSettings, profile: UUID?) -> AppSettings {
        var out = settings
        out.setDownloadLocation(.init(folder: folder.standardizedFileURL.path == downloads.standardizedFileURL.path ? nil : folder.path), profileID: profile)
        return out
    }
}
