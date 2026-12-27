import CraCore
import CraEngine
import Foundation

/// The command bar's search of Chromium's history (Services/ChromiumHistory.swift): an order to the engine, which
/// answers with historyFound.
extension Shell {
    struct FoundPage: Decodable {
        var url: String
        var title: String
        var visitCount: Int
        var lastVisit: Double
    }

    func historyFound(_ id: UUID, _ pages: [FoundPage]) -> Bool {
        guard let search = shared.historySearch, search.id == id else { return false }
        shared.historySearch = nil
        search.done(pages.map { ["url": $0.url, "title": $0.title, "visitCount": NSNumber(value: $0.visitCount),
                                 "lastVisit": NSNumber(value: $0.lastVisit)] })
        return true
    }
}

extension Shared {
    func connectHistory() {
        CraEngineRuntime.searches = { [weak self] text, count, done in
            MainActor.assumeIsolated {
                guard let self, let shell = self.current else { return done([]) }
                let id = UUID()
                // ChromiumHistory drops the answer to any search but its last.
                self.historySearch = (id, done)
                shell.order("searchHistory", id: id, text: text, n: count)
            }
        }
        CraEngineRuntime.deletes = { [weak self] url in
            MainActor.assumeIsolated { self?.current?.order("deleteHistory", text: url) }
            return true
        }
    }
}

/// What is deleted on chrome://settings and chrome://history leaves Yor's own history, the suggestions and the archive too.
extension Shared {
    /// The page `id` was loaded: heard from now on when it is one of the two. A tab's, a Little Window's or a Peek's.
    func hearsDeletions(_ id: UUID, at url: String) {
        guard let what = DesktopHistoryDeletion.page(url), let browser = pages[id]?.browser, let from = historyPlace(of: id) else { return }
        browser.sendDevToolsMethod("Runtime.evaluate", params: DesktopHistoryDeletion.parameters(what)) { [weak self, weak browser] result, _ in
            MainActor.assumeIsolated {
                guard let self, let browser else { return }
                switch DesktopHistoryDeletion.heard(result, on: what, now: Date()) {
                // In a container's tab it is the container's own history that goes.
                case .cleared(let range): if TabContainerRule.clearsCommandBarHistory(inContainer: from.container) { self.store.clearHistory(range) }
                case .deleted(let urls): self.store.forgetPagesDeletedInHistory(urls, profilePath: from.path)
                case .nothing: break
                }
                guard self.pages[id]?.browser === browser else { return }
                if DesktopHistoryDeletion.waitsAgain(result, at: browser.currentURL, for: what) { self.hearsDeletions(id, at: browser.currentURL) } else if DesktopHistoryDeletion.page(browser.currentURL) == nil {
                    // A page whose DevTools are open is never put to sleep.
                    browser.wire.letGo(id)
                }
            }
        }
    }

    /// The folder of the profile the page `id` loads in (none: Default's), and its container; nil for an incognito page.
    private func historyPlace(of id: UUID) -> (path: String?, container: TabContainer?)? {
        if store.item(id) != nil { return store.isIncognito(item: id) ? nil : (store.profilePath(item: id), store.container(ofItem: id)) }
        for shell in windows.values {
            if let page = shell.littlePage, page.id == id { return (page.profile.map(Self.folder), store.container(shell.littleContainer)) }
            if let source = shell.peeks[id]?.source { return store.isIncognito(item: source) ? nil : (store.profilePath(item: source), store.container(ofItem: source)) }
        }
        return nil
    }
    private static func folder(_ profile: String) -> String { AppPaths.chromiumCache.appendingPathComponent(profile, isDirectory: true).path }
}
