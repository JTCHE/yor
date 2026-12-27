import AppKit
import CraCore
import Foundation

/// The Mac's HiddenPage (Services/LiveCalendarClient.swift) on the engine's own (cra_desktop/hidden_pages.cc): a page no one
/// sees, in a profile, asked over Chrome's debugging protocol, and closed by its owner.
@MainActor
final class HiddenPage {
    static var onClose: (@MainActor () -> Void)?
    /// By their id, for what the engine says of them; and whether it has any.
    private static var pages: [UUID: HiddenPage] = [:]
    static var engineHas = false
    static var count: Int { pages.count }

    static let runWhileLoadingAfter: TimeInterval = 5

    private let id = UUID()
    private var script: String?
    private var answer: ((String?) -> Void)?
    private var watch: ((String, [String: String]) -> String?)?
    private var isSignIn: (String) -> Bool = { _ in false }
    private var requestURLs: [String: String] = [:]
    private var committed = false, loading = true, runs = false
    private var calls = 0, asked: Int?

    /// `pollInterval` is the Mac's, which asks its page how far it is; the engine tells here.
    init(url: String, profilePath: String?, script: String, timeout: TimeInterval = 25, pollInterval: TimeInterval = 0, answer: @escaping (String?) -> Void) {
        (self.script, self.answer) = (script, answer)
        open(url, profilePath, timeout: timeout)
    }

    init(url: String, profilePath: String?, watch: @escaping (String, [String: String]) -> String?, isSignIn: @escaping (String) -> Bool,
         timeout: TimeInterval = 30, answer: @escaping (String?) -> Void) {
        (self.watch, self.isSignIn, self.answer) = (watch, isSignIn, answer)
        open(url, profilePath, timeout: timeout)
    }

    private func open(_ url: String, _ profilePath: String?, timeout: TimeInterval) {
        guard Self.engineHas, let shared = Shared.running else { return after(0) { $0.reply(nil) } }
        Self.pages[id] = self
        // `n`: its requests are told from the first.
        shared.tellEngine("hiddenPage", id: id, text: url, title: "open", n: watch == nil ? 0 : 1, profile: profilePath.map { URL(fileURLWithPath: $0).lastPathComponent })
        after(timeout) { $0.reply(nil) }
    }

    /// From the engine: `title` of the page `id`, `text` with it.
    static func told(_ command: ShellCommand) -> Bool {
        switch command.title {
        case "ready": engineHas = true
        case "idle": CGEventSource.told(idle: TimeInterval(command.n ?? 0))
        default:
            guard let id = command.id, let page = pages[id] else { return false }
            page.told(command.title ?? "", command.text ?? "")
        }
        return true
    }

    private func told(_ what: String, _ text: String) {
        switch what {
        case "committed":
            if watch != nil, isSignIn(text) { return reply(#"{"error":"status","status":401}"#) }
            guard !committed else { return }
            committed = true
            // One that keeps a load going gets its script anyway.
            after(Self.runWhileLoadingAfter) { $0.run() }
        case "loaded":
            loading = false
            run()
        case "said": said(text)
        case "gone": reply(nil)
        default: break
        }
    }

    private func said(_ text: String) {
        guard let message = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return }
        if let id = message["id"] as? Int {
            guard id == asked else { return }
            let result = (message["result"] as? [String: Any])?["result"] as? [String: Any]
            return reply(result?["value"] as? String)
        }
        guard let watch, script == nil, let method = message["method"] as? String, let params = message["params"] as? [String: Any], let request = params["requestId"] as? String else { return }
        var url: String?, headers: [String: String] = [:]
        switch method {
        case "Network.requestWillBeSent":
            let sent = params["request"] as? [String: Any]
            url = sent?["url"] as? String
            headers = sent?["headers"] as? [String: String] ?? [:]
            if let url { requestURLs[request] = url }
        case "Network.requestWillBeSentExtraInfo":
            url = requestURLs[request]
            headers = params["headers"] as? [String: String] ?? [:]
        default: return
        }
        guard let url, let found = watch(url, headers) else { return }
        script = found
        send("Network.disable", [:])
        evaluate(found)
    }

    private func run() {
        guard watch == nil, committed, !runs, let script else { return }
        runs = true
        evaluate(script)
    }

    private func evaluate(_ script: String) {
        send("Runtime.evaluate", ["expression": script, "awaitPromise": true, "returnByValue": true])
        asked = calls
    }

    private func send(_ method: String, _ params: [String: Any]) {
        calls += 1
        guard let data = try? JSONSerialization.data(withJSONObject: ["id": calls, "method": method, "params": params]) else { return }
        Shared.running?.tellEngine("hiddenPage", id: id, text: String(decoding: data, as: UTF8.self), title: "send")
    }

    private func reply(_ value: String?) {
        let done = answer
        answer = nil
        done?(value)
    }

    func close() {
        answer = nil
        guard Self.pages.removeValue(forKey: id) != nil else { return }
        Shared.running?.tellEngine("hiddenPage", id: id, title: "close")
        Self.onClose?()
    }

    private func after(_ time: TimeInterval, _ then: @escaping @MainActor (HiddenPage) -> Void) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(time))
            if let self { then(self) }
        }
    }
}
