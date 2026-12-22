import Foundation

/// "Always keep these sites active" and "Sites kept light" on Windows and Linux (KeepActiveSitesView): the sheet, and what is done in it.
public struct DesktopKeepActive: Encodable, Equatable, Sendable {
    /// Whose sites they are.
    public enum List: Sendable {
        case active, light

        var path: WritableKeyPath<AppSettings, [KeepActiveSite]> { self == .active ? \.keepActiveSites : \.lightWebsiteList }
    }
    public var title: String
    public var subtitle: String
    public var empty: String
    public var footnote: String
    public struct Site: Encodable, Equatable, Sendable {
        public var id: UUID
        public var host: String
        public var subdomains: Bool
    }
    public var sites: [Site]
    /// Add Site ▸ Currently Open Sites.
    public var open: [String]

    /// `addresses`: the open tabs', none of them incognito.
    public init(_ settings: AppSettings, list: List = .active, addresses: [String]) {
        switch list {
        case .active:
            title = L10n.tr("Always keep these sites active")
            subtitle = L10n.tr("Their tabs stay in memory and keep running while hidden.")
            empty = L10n.tr("Tabs on the sites you add here are never put to sleep or frozen, however long they stay hidden.")
            footnote = L10n.tr("“example.com” with its subdomains also covers app.example.com, never notexample.com. The same list is at chrome://settings/performance.")
        case .light:
            title = L10n.tr("Sites kept light")
            subtitle = L10n.tr("Dark websites leaves their pages as the site draws them.")
            empty = L10n.tr("Pages on the sites you add here are never drawn dark. The Site Control Center’s Dark Website switch adds and removes the site you’re on.")
            footnote = L10n.tr("“example.com” with its subdomains also covers app.example.com, never notexample.com.")
        }
        sites = settings[keyPath: list.path].map { .init(id: $0.id, host: $0.host, subdomains: $0.includesSubdomains) }
        var counts: [String: Int] = [:]
        for url in addresses where url.hasPrefix("http") && !(list == .active ? settings.keepsActive(url: url) : settings.keepsLight(url: url)) {
            if let host = AppSettings.siteKey(for: url) { counts[host, default: 0] += 1 }
        }
        open = counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(20).map(\.key)
    }

    public enum Act: Equatable, Sendable {
        /// "" to type one.
        case add(String)
        case host(UUID, String)
        case subdomains(UUID, Bool)
        case remove(UUID)
        case close
    }

    /// False when there is no such site.
    public static func act(_ act: Act, on list: List = .active, in settings: inout AppSettings) -> Bool {
        let path = list.path
        func edit(_ id: UUID, _ change: (inout KeepActiveSite) -> Void) -> Bool {
            guard let i = settings[keyPath: path].firstIndex(where: { $0.id == id }) else { return false }
            change(&settings[keyPath: path][i])
            return true
        }
        switch act {
        case .add(let host): settings[keyPath: path].append(.init(host: host))
        case .host(let id, let host): return edit(id) { $0.host = host }
        case .subdomains(let id, let on): return edit(id) { $0.includesSubdomains = on }
        case .remove(let id):
            guard settings[keyPath: path].contains(where: { $0.id == id }) else { return false }
            settings[keyPath: path].removeAll { $0.id == id }
        case .close: settings[keyPath: path] = KeepActiveSite.tidied(settings[keyPath: path])
        }
        return true
    }
}
