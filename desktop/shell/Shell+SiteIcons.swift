import CraCore
import Foundation

/// A site whose icon was asked for: where the engine is with it.
struct SiteIconAsk {
    var fetch: SiteIconQueue.Fetch
    /// The row's address, which the icon is kept for.
    var page: String
}

/// SiteIconLoader.swift: the icon of a row that has none, from its site's home page, without cookies, once a launch. The engine
/// makes the requests (engine/chromium/cra_desktop/page_icons.h).
extension Shared {
    /// How long one site may hold a place in the queue, and how many of its icons are tried.
    private static let siteIconDeadline = Duration.seconds(30), siteIconCandidates = 4

    func wantIcon(_ row: SiteIconQueue.Row) {
        guard siteIcons.want(row), let host = SiteIconQueue.key(for: row) else { return }
        if siteIconPages[host] == nil { siteIconPages[host] = row.url }
        pumpSiteIcons()
    }

    private func pumpSiteIcons() {
        while let fetch = siteIcons.next() {
            let id = UUID()
            siteIconAsks[id] = SiteIconAsk(fetch: fetch, page: siteIconPages[fetch.host] ?? fetch.origin.absoluteString)
            tellEngine("iconPage", id: id, text: fetch.origin.absoluteString, n: local(fetch))
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: Self.siteIconDeadline)
                self?.endSiteIcon(id)
            }
        }
    }

    private func local(_ fetch: SiteIconQueue.Fetch) -> Int { SiteIcon.isLocal(host: fetch.origin.host ?? "") ? 1 : 0 }

    private func endSiteIcon(_ id: UUID) {
        guard let ask = siteIconAsks.removeValue(forKey: id) else { return }
        siteIcons.finished(ask.fetch.host)
        pumpSiteIcons()
    }

    /// From the engine, true when what the windows show changed.
    func siteIcon(_ command: ShellCommand) -> Bool {
        switch command.do {
        case .pageIcon:
            guard let id = command.id, let url = command.url, let print = command.title else { return false }
            icons.shows(id, url: url, print: print, incognito: command.on == true)
            return true
        case .iconsTaken:
            icons.taken((command.text ?? "").split(separator: "\n").map(String.init))
            return true
        case .iconPage:
            guard let id = command.id, let ask = siteIconAsks[id] else { return false }
            // A site that can't be reached isn't asked again.
            guard command.on == true else { endSiteIcon(id); return false }
            let base = command.url.flatMap(URL.init(string:)) ?? ask.fetch.origin
            let found = SiteIcon.candidates(html: command.title ?? "", base: base).filter { SiteIcon.mayFetch($0, for: ask.fetch.origin) }
            guard !found.isEmpty else { endSiteIcon(id); return false }
            tellEngine("iconFetch", id: id, text: found.prefix(Self.siteIconCandidates).map(\.absoluteString).joined(separator: "\n"), title: ask.page, n: local(ask.fetch))
            return false
        case .iconFetched:
            if let id = command.id { endSiteIcon(id) }
            return false
        default: return false
        }
    }
}

extension Shell {
    /// A row on screen has no icon to show. A suggestion's site the person may never have been to is never asked.
    func wantIcon(_ command: ShellCommand) -> Bool {
        guard let url = command.url, !url.isEmpty else { return false }
        let preset = command.id == nil && commandBar.result.items.contains { $0.url == url && $0.isPresetSite }
        let onScreen = command.id.flatMap { store.spaceID(ofItem: $0) }.map { $0 == store.focusedSpaceID } ?? true
        shared.wantIcon(.init(url: url, iconKey: FaviconKey.sectionKey(for: url), preset: preset, visible: onScreen, incognito: incognito))
        return false
    }
}
