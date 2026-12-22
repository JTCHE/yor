import Foundation

/// "Always keep these sites active" on Windows and Linux (KeepActiveSitesView): its sheet, and what is done in it.
public struct DesktopKeepActive: Encodable, Equatable, Sendable {
    public struct Site: Encodable, Equatable, Sendable {
        public var id: UUID
        public var host: String
        public var subdomains: Bool
    }
    public var sites: [Site]
    /// Add Site ▸ Currently Open Sites.
    public var open: [String]

    /// `addresses`: the open tabs', none of them incognito.
    public init(_ settings: AppSettings, addresses: [String]) {
        sites = settings.keepActiveSites.map { .init(id: $0.id, host: $0.host, subdomains: $0.includesSubdomains) }
        var counts: [String: Int] = [:]
        for url in addresses where url.hasPrefix("http") && !settings.keepsActive(url: url) {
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
    public static func act(_ act: Act, in settings: inout AppSettings) -> Bool {
        func edit(_ id: UUID, _ change: (inout KeepActiveSite) -> Void) -> Bool {
            guard let i = settings.keepActiveSites.firstIndex(where: { $0.id == id }) else { return false }
            change(&settings.keepActiveSites[i])
            return true
        }
        switch act {
        case .add(let host): settings.keepActiveSites.append(.init(host: host))
        case .host(let id, let host): return edit(id) { $0.host = host }
        case .subdomains(let id, let on): return edit(id) { $0.includesSubdomains = on }
        case .remove(let id):
            guard settings.keepActiveSites.contains(where: { $0.id == id }) else { return false }
            settings.keepActiveSites.removeAll { $0.id == id }
        case .close: settings.tidyKeepActiveSites()
        }
        return true
    }
}
