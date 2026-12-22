import Foundation

/// Settings ▸ Sync on Windows and Linux: the Mac's card (UI/Settings/SyncSection.swift) without iCloud, which only Apple's
/// systems have. Its words are the Mac's, said of a computer.
public struct DesktopSync: Equatable, Sendable {
    /// The folder the user picked; nil with sync off.
    public var folder: String?
    public var error: String?
    /// The bundle found there waits for "Use the sidebar from your other computer?".
    public var asks: Bool
    /// A bundle is there in part: its sync program is still bringing the rest.
    public var arriving: Bool
    public var lastSync: Date?
    public var otherDevices: [String]
    /// An export or an import runs.
    public var transferring: Bool
    /// What the last action came to, in place of the footnote.
    public var notice: String?

    public init(folder: String? = nil, error: String? = nil, asks: Bool = false, arriving: Bool = false, lastSync: Date? = nil, otherDevices: [String] = [],
                transferring: Bool = false, notice: String? = nil) {
        (self.folder, self.error, self.asks, self.arriving) = (folder, error, asks, arriving)
        (self.lastSync, self.otherDevices, self.transferring, self.notice) = (lastSync, otherDevices, transferring, notice)
    }

    /// What a folder is picked for, its panel's title and the row's button.
    public enum Pick: String, Sendable, CaseIterable {
        case sync = "syncFolder", export = "syncExport", `import` = "syncImport"

        public var title: String {
            switch self {
            case .sync: L10n.tr("Choose a folder your computers share, in Dropbox, OneDrive or a similar service")
            case .export: L10n.tr("Choose where to save a “Cra” folder with your sidebar, settings, shortcuts and easels")
            case .import: L10n.tr("Choose the folder that holds the exported “Cra” folder, or that folder itself")
            }
        }
    }

    public static let stop = "syncStop"
    static var footnote: String { L10n.tr("Spaces, tabs, settings and shortcuts sync. Logins and history stay on each computer.") }

    /// `home`: the user's folder, written "~".
    func section(home: String, now: Date) -> DesktopSettings.Section {
        typealias Row = DesktopSettings.Row
        var rows: [Row] = []
        if let folder {
            rows.append(Row(id: Self.stop, title: L10n.tr("Sync folder"), detail: Self.shown(folder, home: home), value: "", button: L10n.tr("Stop Syncing")))
            rows.append(Row(id: "syncStatus", title: status(now: now), detail: "", value: "",
                            note: otherDevices.isEmpty ? "" : L10n.tr("Also on \(otherDevices.joined(separator: ", "))"), failed: error != nil))
        } else {
            rows.append(Row(id: Pick.sync.rawValue, title: L10n.tr("Sync through a folder in Dropbox, OneDrive or a similar service"), detail: "", value: "", button: L10n.tr("Use a Folder…")))
        }
        rows.append(Row(id: "settingsFile", title: L10n.tr("Settings file"), detail: "", value: "",
                        buttons: [.init(value: Pick.export.rawValue, title: L10n.tr("Export…")), .init(value: Pick.import.rawValue, title: L10n.tr("Import…"))], busy: transferring))
        return .init(title: L10n.tr("Sync"), rows: rows, footnote: notice.map { Self.words($0) } ?? Self.footnote)
    }

    /// A path as the Mac writes one: the user's folder is "~".
    public static func shown(_ path: String, home: String = NSHomeDirectory()) -> String {
        path == home ? "~" : path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    func status(now: Date) -> String {
        if let error { return Self.words(error) }
        if arriving { return L10n.tr("Waiting for your other computer’s sidebar to arrive…") }
        if asks { return L10n.tr("Waiting for your choice") }
        return lastSync.map { L10n.tr("Synced \(Self.ago($0, now: now))") } ?? L10n.tr("Not synced yet")
    }

    /// RelativeDateTimeFormatter's full style, which Foundation has on Apple's systems alone.
    static func ago(_ date: Date, now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        guard seconds > 0 else { return L10n.tr("just now") }
        return seconds < 60 ? DesktopLanguage.ago(seconds, .second) : seconds < 3600 ? DesktopLanguage.ago(seconds / 60, .minute)
            : seconds < 86400 ? DesktopLanguage.ago(seconds / 3600, .hour) : DesktopLanguage.ago(seconds / 86400, .day)
    }

    /// The sync service's lines, which it says of Macs.
    public static func words(_ line: String, in catalog: L10nCatalog = L10n.catalog) -> String {
        let own = { (words: String) in catalog.lookup(words) }
        // In another language "computer" may take other words around it: the translators give the pairs the lines have.
        let pairs = catalog.language == "en" ? [] : [(own(L10n.key("your other Mac")), own(L10n.key("your other computer"))), (own(L10n.key("this Mac")), own(L10n.key("this computer")))]
        let line = pairs.reduce(line) { line, pair in
            let capital = { (s: String) in s.prefix(1).uppercased() + s.dropFirst() }
            return line.replacingOccurrences(of: pair.0, with: pair.1).replacingOccurrences(of: capital(pair.0), with: capital(pair.1))
        }
        return line.replacingOccurrences(of: "\\bMac(s?)\\b", with: own(L10n.key("computer")) + "$1", options: .regularExpression)
    }
}

extension DesktopDialog {
    /// SyncSection's "Use the sidebar from your other Mac?": the first button takes that one, the second keeps this computer's.
    /// The Mac's "Replace It with This Mac’s" doesn't fit the sheet, so the message says that part.
    public static func useOtherSidebar(_ found: SyncBundleSummary) -> DesktopDialog {
        .init(title: L10n.tr("Use the sidebar from your other computer?"),
              message: describe(found) + " " + L10n.tr("Using it replaces this computer’s sidebar, settings and shortcuts, and adds its easels without removing any of this computer’s. Keep Mine replaces it with this computer’s."),
              actions: [DialogAction(L10n.tr("Use That Sidebar")), DialogAction(L10n.tr("Keep Mine"), role: .secondary), .cancel])
    }

    /// SyncSection's "Import these settings?".
    public static func importSettings(_ found: SyncBundleSummary) -> DesktopDialog {
        .init(title: L10n.tr("Import these settings?"),
              message: describe(found) + " " + L10n.tr("Importing replaces this computer’s sidebar, settings and shortcuts, and adds its easels without removing any of this computer’s."),
              actions: [DialogAction(L10n.tr("Import")), .cancel])
    }

    private static func describe(_ s: SyncBundleSummary) -> String {
        let when = DesktopLanguage.dates()
        (when.dateStyle, when.timeStyle) = (.medium, .short)
        return L10n.tr("\(s.device) saved \(L10n.plural("%lld spaces", one: "%lld space", s.spaces)) and \(L10n.plural("%lld tabs", one: "%lld tab", s.tabs)) on \(when.string(from: s.writtenAt)).")
    }
}
