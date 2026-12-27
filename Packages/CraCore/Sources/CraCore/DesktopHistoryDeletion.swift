import Foundation

/// Chromium's own pages on Windows and Linux, heard as they delete history (BrowserManager.watchClearBrowsingData and
/// watchDeletedPages on the Mac): what goes there leaves the command bar, history_search and the archive too. What anything else
/// deletes, an extension's chrome.history for one, only the engine could tell.
public enum DesktopHistoryDeletion {
    public enum Page: Equatable, Sendable {
        /// chrome://settings, whose Delete browsing data is a dialog on any of its pages.
        case settings
        /// chrome://history, by date or by group.
        case history
    }

    public enum Heard: Equatable {
        /// Delete browsing data, with history ticked.
        case cleared(BrowsingDataClear.Range)
        /// Visits to these were deleted: the profile's History says which have others left (DeletedHistoryPages).
        case deleted([String])
        /// Nothing of ours went, or the page did.
        case nothing
    }

    public static func page(_ url: String) -> Page? {
        guard let parts = URLComponents(string: url), parts.scheme == "chrome" else { return nil }
        return switch parts.host { case "settings": .settings; case "history": .history; default: nil }
    }

    /// The `Runtime.evaluate` that waits for the page to delete something: it answers once, and is asked again.
    public static func parameters(_ page: Page) -> String {
        let asked: [String: Any] = ["expression": page == .settings ? settings : history, "returnByValue": true, "awaitPromise": true]
        return (try? JSONSerialization.data(withJSONObject: asked, options: [.sortedKeys])).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    /// What the answer to it says; `result`: DevTools', nil when the page went first.
    public static func heard(_ result: String?, on page: Page, now: Date) -> Heard {
        guard let result, let whole = (try? JSONSerialization.jsonObject(with: Data(result.utf8))) as? [String: Any],
              let text = (whole["result"] as? [String: Any])?["value"] as? String else { return .nothing }
        switch page {
        case .settings: return BrowsingDataClear.historyRange(messageJSON: text, now: now).map(Heard.cleared) ?? .nothing
        case .history:
            guard let urls = try? JSONDecoder().decode([String].self, from: Data(text.utf8)), !urls.isEmpty else { return .nothing }
            return .deleted(urls)
        }
    }

    /// Whether to wait again: the page is there, and was heard. A page this script finds nothing on isn't asked over and over.
    public static func waitsAgain(_ result: String?, at url: String, for page: Page) -> Bool {
        guard self.page(url) == page, let result, let whole = (try? JSONSerialization.jsonObject(with: Data(result.utf8))) as? [String: Any] else { return false }
        return (whole["result"] as? [String: Any])?["value"] is String
    }

    // Asked again after a navigation, DevTools may run it on the page that came instead.
    private static let settings = """
    (() => {
      if (location.origin !== 'chrome://settings' || typeof chrome?.send !== 'function') return null;
      return window.__craClearBrowsingData ??= new Promise(resolve => {
        const send = chrome.send;
        chrome.send = function (name, args) {
          if (name === 'clearBrowsingData') {
            chrome.send = send;
            window.__craClearBrowsingData = null;
            resolve(JSON.stringify((args ?? []).slice(1)));
          }
          return send.apply(this, arguments);
        };
      });
    })()
    """

    // Heard once Chromium has deleted them: the list says so when its removeVisits is done, the groups when they tell the page. The
    // page keeps what it deletes until it is asked again.
    private static let history = """
    (async () => {
      if (location.origin !== 'chrome://history') return null;
      if (document.readyState !== 'complete') await new Promise(done => addEventListener('load', done, { once: true }));
      const s = window.__craDeletedPages ??= { urls: [], tell: null, hears: false };
      if (!s.hears) {
        s.hears = true;
        const page = await import('chrome://history/history.js');
        const deleted = urls => { s.urls.push(...urls); s.tell?.(); };
        const list = page.BrowserProxyImpl.getInstance().handler, remove = list.removeVisits;
        list.removeVisits = function (visits) {
          const done = remove.apply(this, arguments);
          done.then(() => deleted(visits.map(v => v.url)), () => {});
          return done;
        };
        page.historyClustersBrowserProxyFactory?.getInstance().callbackRouter.onVisitsRemoved.addListener(visits =>
          deleted(visits.flatMap(v => [v.rawVisitData, ...v.duplicates].map(r => r.url))));
      }
      if (!s.urls.length) await new Promise(tell => { s.tell = tell; });
      return JSON.stringify(s.urls.splice(0));
    })()
    """
}
