// What the shared app files ask of the engine (Sources/CraEngine/include/CraEngine.h), for Windows and Linux.
import Foundation

public enum CraEngineRuntime {
    /// Set by the shell when the engine can answer; until then there is no history of Chromium's.
    nonisolated(unsafe) public static var searches: ((String, Int, @escaping ([[String: Any]]) -> Void) -> Void)?
    nonisolated(unsafe) public static var deletes: ((String) -> Bool)?

    public static func searchHistory(_ query: String, profilePath: String?, maxCount: Int,
                                     completion: @escaping ([[String: Any]]) -> Void) {
        if let searches { searches(query, maxCount, completion) } else { completion([]) }
    }
    public static func deleteHistoryURL(_ url: String, profilePath: String?) -> Bool { deletes?(url) ?? false }

    /// Something for the engine itself, not for one of its windows: `do`, with a text, a name or a number. Any thread.
    nonisolated(unsafe) public static var orders: ((_ verb: String, _ text: String?, _ id: UUID?, _ n: Int?) -> Void)?

    /// Runs a script on a page and gives back its answer.
    nonisolated(unsafe) public static var asks: ((_ page: UUID, _ script: String, _ done: @escaping (String) -> Void) -> Void)?
    /// A live folder plugin's GET, or a POST of `json`, its redirects not followed. Set by the shell (Shell+LiveFolders.swift). Called on the main thread.
    nonisolated(unsafe) public static var fetches: ((_ url: String, _ json: String?, _ headers: [String: String]?, _ profilePath: String?,
                                                     _ done: @escaping @Sendable (Int, String, String) -> Void) -> Void)?
    /// `completion` gets the status (0: it failed), where it ended or is sent on to, the MIME type, left empty, and the text.
    public static func fetchPluginURL(_ url: String, headers: [String: String]?, profilePath: String?,
                                      completion: @escaping @Sendable (Int, String, String, String) -> Void) {
        guard let fetches else { return completion(0, url, "", "") }
        fetches(url, nil, headers, profilePath) { completion($0, $1, "", $2) }
    }
    public static func postPluginURL(_ url: String, json: String, headers: [String: String]?, profilePath: String?,
                                     completion: @escaping @Sendable (Int, String, String, String) -> Void) {
        guard let fetches else { return completion(0, url, "", "") }
        fetches(url, json, headers, profilePath) { completion($0, $1, "", $2) }
    }

    // The parts of the bridge the shared files look for before they use them.
    public static func responds(to name: String) -> Bool { ["setContentBlockingPausedHosts:", "synchronizeBundledNetworkFilter"].contains(name) }
    public static func setContentBlockingEnabled(_ on: Bool) { orders?("blocking", nil, nil, on ? 1 : 0) }
    public static func setContentBlockingPausedHosts(_ hosts: [String]) { orders?("pausedHosts", hosts.joined(separator: "\n"), nil, nil) }
    public static func setBlockedDomains(_ domains: [String]) { orders?("blockedDomains", domains.joined(separator: "\n"), nil, nil) }
    /// The network rules follow each ChromiumFilterLists.publish by themselves.
    public static func synchronizeBundledNetworkFilter() {}
    public static func liveBrowserCount() -> Int { 1 }
    /// `main` before each document's own scripts, in every frame, in the page's own world.
    public static func setDocumentStartScript(_ main: String, isolatedScript: String, world: String) { orders?("pageScript", main, nil, nil) }
}

/// A page, as the shared files know it.
@MainActor
open class CraBrowser {
    public let id: UUID
    public var currentURL: String
    /// Its DevTools and the rest agents use (AgentPage.swift).
    public let wire = BrowserWire()
    public init(id: UUID, url: String) { (self.id, currentURL) = (id, url) }

    /// Runs the `expression` of `params` in Cra's world; `completion` has what it gives, as text, when `params` ask for it.
    public func evaluate(inIsolatedWorld world: String, params: String, completion: @escaping (String?, String?) -> Void) {
        guard let call = try? JSONSerialization.jsonObject(with: Data(params.utf8)) as? [String: Any], let script = call["expression"] as? String else { return }
        if call["returnByValue"] as? Bool == true, let asks = CraEngineRuntime.asks { return asks(id, script) { completion($0, nil) } }
        CraEngineRuntime.orders?("evaluate", script, id, nil)
    }
    private var tinted = false
    /// The engine's own drawing of a Boost's tint (Boost.Colorize), "" for none.
    public func setBoostTint(_ tint: String?) {
        guard tint != nil || tinted else { return }
        tinted = tint != nil
        CraEngineRuntime.orders?("boostTint", tint ?? "", id, nil)
    }
    /// The zoom of the page's site: what the engine last said of it, and another for all its pages.
    public var zoom = 0.0
    public func zoomLevel() -> Double { zoom }
    public func setZoomLevel(_ level: Double) {
        zoom = level
        CraEngineRuntime.orders?("zoomSite", "\(level)", id, nil)
    }
    /// In the page's own world.
    public func executeJavaScript(_ script: String) { CraEngineRuntime.orders?("evaluateInPage", script, id, nil) }
}

/// Objective-C's selectors, by name.
public func NSSelectorFromString(_ name: String) -> String { name }
