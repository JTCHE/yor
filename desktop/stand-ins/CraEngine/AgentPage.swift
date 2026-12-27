// The parts of a page the agents' server uses (Services/MCP*.swift), on the engine's own (cra_desktop/agents.cc): its DevTools
// protocol, windowless pages, their downloads, and what holds back menus and drags while an agent has the pointer.
import Foundation

/// How far a download of an agent's has come (CraEngine.h's).
public struct CraDownloadInfo: Sendable {
    public enum State: Int, Sendable { case inProgress, complete, cancelled, interrupted }
    public var state: State
    public var receivedBytes, totalBytes: Int64
    public var suggestedName: String
    public init(state: State, receivedBytes: Int64, totalBytes: Int64, suggestedName: String) {
        (self.state, self.receivedBytes, self.totalBytes, self.suggestedName) = (state, receivedBytes, totalBytes, suggestedName)
    }
}

/// What the shell knows of a page, and the calls to its DevTools under way.
@MainActor
public final class BrowserWire {
    /// Set by the shell: something for the engine to do to the page `id`.
    public static var orders: ((_ id: UUID, _ what: String, _ text: String?, _ n: Int?, _ profile: String?) -> Void)?
    /// The windowless pages there are, for what the engine says of them.
    private static var agents: [UUID: CraBrowser] = [:]
    public static func agent(_ id: UUID) -> CraBrowser? { agents[id] }
    static func keep(_ page: CraBrowser) { agents[page.id] = page }
    /// It is the person's from now on, or closed.
    public static func drop(_ page: CraBrowser) { if agents[page.id] === page { agents[page.id] = nil } }

    public var profilePath: String?
    public var isAgent = false, isIncognito = false, isCreated = true, isClosed = false, isLoading = false
    public var hasCommittedLoad = true
    public var title = ""
    /// Chrome's own number for the tab, in the rules its extensions make.
    public var tabNumber: Int?
    /// What the shell keeps with the page.
    public var kept: AnyObject?

    fileprivate var events: ((String, String) -> Void)?
    fileprivate var silent = false
    fileprivate var drag: String?
    fileprivate var download: ((CraDownloadInfo) -> Void)?
    fileprivate var downloadReady = true
    /// Its DevTools were spoken to.
    private var talks = false
    private var calls: [Int: (String?, String?) -> Void] = [:], last = 0

    fileprivate func call(_ page: CraBrowser, _ method: String, _ params: String, _ done: @escaping (String?, String?) -> Void) {
        guard !isClosed else { return done(nil, "The page is closed.") }
        guard let name = try? JSONEncoder().encode(method), Self.orders != nil else { return done(nil, "The page has no DevTools.") }
        // The engine's own, beside Chrome's.
        if method == "Cra.reclaimMemory" {
            CraEngineRuntime.orders?("reclaimMemory", nil, nil, nil)
            return done("{}", nil)
        }
        last += 1
        talks = true
        calls[last] = done
        Self.orders?(page.id, "send", #"{"id":\#(last),"method":\#(String(decoding: name, as: UTF8.self)),"params":\#(params)}"#, nil, nil)
    }

    /// A message of the page's DevTools: an answer or an event. A picture's is long, so what it holds is cut out of it as text
    /// where it is as Chromium writes it.
    public func heard(_ message: String) {
        func inner(_ text: Substring) -> String? { text.hasSuffix("}") ? String(text.dropLast()) : nil }
        if message.hasPrefix(#"{"id":"#) {
            let after = message.dropFirst(6), digits = after.prefix { $0.isNumber }, rest = after.dropFirst(digits.count)
            if let id = Int(digits), rest.hasPrefix(#","result":"#), let result = inner(rest.dropFirst(10)) { return answered(id, result, nil) }
        }
        guard let whole = (try? JSONSerialization.jsonObject(with: Data(message.utf8))) as? [String: Any] else { return }
        func text(_ value: Any?) -> String {
            String(decoding: (value.flatMap { try? JSONSerialization.data(withJSONObject: $0) }) ?? Data("{}".utf8), as: UTF8.self)
        }
        if let id = (whole["id"] as? NSNumber)?.intValue {
            if let error = whole["error"] as? [String: Any] { return answered(id, nil, error["message"] as? String ?? "Chromium refused.") }
            return answered(id, text(whole["result"]), nil)
        }
        guard let method = whole["method"] as? String else { return }
        // CraEngine.h's interceptedDragData.
        if method == "Input.dragIntercepted", let dragged = (whole["params"] as? [String: Any])?["data"] as? [String: Any] {
            let data = text(dragged)
            drag = data.utf8.count > 65_536 ? #"{"oversized":true}"# : data
        }
        events?(method, text(whole["params"]))
    }
    private func answered(_ id: Int, _ result: String?, _ error: String?) { calls.removeValue(forKey: id)?(result, error) }

    public func downloaded(_ info: CraDownloadInfo, ready: Bool) {
        downloadReady = ready
        download?(info)
        if info.state != .inProgress { download = nil }
    }
    public func downloadSettled() { downloadReady = true }

    /// Its DevTools were only for something that is over; an agent that has them keeps them.
    public func letGo(_ page: UUID) {
        guard talks, !isClosed, events == nil, calls.isEmpty else { return }
        talks = false
        Self.orders?(page, "leave", nil, nil, nil)
    }

    /// The page is gone: whoever waits for it hears so.
    public func gone(_ page: UUID? = nil) {
        guard !isClosed else { return }
        if let page, talks { Self.orders?(page, "leave", nil, nil, nil) }
        (isClosed, isLoading, events, download) = (true, false, nil, nil)
        let waiting = calls.values
        calls = [:]
        for done in waiting { done(nil, "The page is closed.") }
    }
}

extension CraBrowser {
    public var profilePath: String? { wire.profilePath }
    public var isAgent: Bool { wire.isAgent }
    public var isIncognito: Bool { wire.isIncognito }
    public var isCreated: Bool { wire.isCreated }
    public var isClosed: Bool { wire.isClosed }
    public var isLoading: Bool { wire.isLoading }
    public var hasCommittedLoad: Bool { wire.hasCommittedLoad }
    public var currentTitle: String { wire.title }

    public func sendDevToolsMethod(_ method: String, params: String, completion: @escaping @Sendable (String?, String?) -> Void) {
        wire.call(self, method, params, completion)
    }
    public var devToolsEventHandler: ((String, String) -> Void)? {
        get { wire.events }
        set {
            let was = wire.events != nil
            wire.events = newValue
            if was != (newValue != nil), !isClosed { BrowserWire.orders?(id, "events", nil, newValue == nil ? 0 : 1, nil) }
        }
    }
    /// No menu comes up on the page meanwhile: an agent's right click is the page's alone.
    public var suppressesContextMenu: Bool {
        get { wire.silent }
        set {
            guard newValue != wire.silent else { return }
            wire.silent = newValue
            if !isClosed { BrowserWire.orders?(id, "menus", nil, newValue ? 0 : 1, nil) }
        }
    }
    /// What the page began to drag while DevTools hold its drags back (Input.dragIntercepted).
    public var interceptedDragData: String? {
        get { wire.drag }
        set { wire.drag = newValue }
    }

    public func loadURL(_ url: String) {
        guard !isClosed else { return }
        wire.isLoading = true
        BrowserWire.orders?(id, "load", url, nil, nil)
    }
    public func reload() { if !isClosed { BrowserWire.orders?(id, "reload", nil, nil, nil) } }
    /// A windowless page of an agent's; any other is its window's to close.
    public func close() {
        guard isAgent, !isClosed else { return }
        wire.gone()
        BrowserWire.drop(self)
        BrowserWire.orders?(id, "close", nil, nil, nil)
    }

    public var agentDownloadReady: Bool { !isClosed && wire.downloadReady }
    public func startAgentDownload(_ url: String, path: String, update: @escaping (CraDownloadInfo) -> Void) -> Bool {
        guard isAgent, isCreated, agentDownloadReady, let data = try? JSONEncoder().encode(["url": url, "path": path]) else { return false }
        (wire.download, wire.downloadReady) = (update, false)
        BrowserWire.orders?(id, "download", String(decoding: data, as: UTF8.self), nil, nil)
        return true
    }
    public func cancelAgentDownload() {
        wire.download = nil
        if !isClosed { BrowserWire.orders?(id, "cancelDownload", nil, nil, nil) }
    }
}

extension CraBrowser {
    /// A page no window shows, for an agent, in the profile at `profilePath`; a clean session's folder has a profile of its own,
    /// empty and never written.
    public convenience init(agentURL url: String, profilePath: String?) {
        self.init(id: UUID(), url: url)
        (wire.isAgent, wire.isCreated, wire.isLoading, wire.hasCommittedLoad, wire.profilePath) = (true, false, true, false, profilePath)
        BrowserWire.keep(self)
        BrowserWire.orders?(id, "open", url, nil, profilePath.map { URL(fileURLWithPath: $0).lastPathComponent })
    }
}

extension CraEngineRuntime {
    /// The empty profile of a clean session goes, with all it held.
    @MainActor public static func endAgentCleanSession(_ folder: String) { BrowserWire.orders?(UUID(), "endClean", folder, nil, nil) }
}
