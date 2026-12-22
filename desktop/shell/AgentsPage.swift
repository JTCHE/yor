#if !canImport(Darwin)
import CraCore
import CraEngine
import Foundation

// What the agents' server (Services/MCPPage.swift and MCPInput.swift, unchanged) asks of a page beside its DevTools, in place of
// the Mac's PageCapture.swift and BrowserManager.swift.

/// Kept with the page, whoever has it.
@MainActor
final class AgentPageState: Hashable {
    let focus = MCPPageFocus()
    var committed = false
    nonisolated static func == (a: AgentPageState, b: AgentPageState) -> Bool { a === b }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    static let captures = PageCaptureQueue<AgentPageState>()
    /// How long a capture Chromium never answers holds the next one back.
    static let limit: TimeInterval = 60
}

extension CraBrowser {
    private var state: AgentPageState {
        if let state = wire.kept as? AgentPageState { return state }
        let state = AgentPageState()
        wire.kept = state
        return state
    }
    var agentFocus: MCPPageFocus { state.focus }
    var hasCommittedDocument: Bool { hasCommittedLoad || state.committed }
    func mainDocumentCommitted() { state.committed = true }
    /// The Mac holds a picture over a page while a capture resizes it; Chromium's own views don't resize here.
    func endCaptureFreeze() {}

    private func captureRejection() -> String? {
        if hasCommittedLoad { mainDocumentCommitted() }
        return PageCaptureReadiness.explicitProblem(isCreated: isCreated, isClosed: isClosed, hasCommittedLoad: hasCommittedLoad, hasCommittedDocument: hasCommittedDocument)
            .map(PageCaptureReadiness.message(for:))
    }

    /// Page.captureScreenshot, once the page's earlier captures have been answered (PageCaptureQueue). Any thread.
    nonisolated func captureScreenshot(params: String, completion: @escaping (String?, String?) -> Void) {
        nonisolated(unsafe) let completion = completion
        let enqueue: @Sendable () -> Void = { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return completion(nil, "The page is gone.") }
                if let message = self.captureRejection() { return completion(nil, message) }
                AgentPageState.captures.run(self.state) { [weak self] done in
                    nonisolated(unsafe) let done = done
                    guard let self else { done(); return completion(nil, "The page is gone.") }
                    if let message = self.captureRejection() { done(); return completion(nil, message) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + AgentPageState.limit) { done() }
                    self.sendDevToolsMethod("Page.captureScreenshot", params: params) { value, error in
                        completion(value, error)
                        done()
                    }
                }
            }
        }
        if Thread.isMainThread { enqueue() } else { DispatchQueue.main.async(execute: enqueue) }
    }
}

/// A page's picture cut, scaled and encoded: the engine's own, as ImageIO's on the Mac.
final class AgentPictures: @unchecked Sendable {
    static let shared = AgentPictures()
    private let lock = NSLock()
    private var waiting: [UUID: (Data?) -> Void] = [:]
    static let limit: TimeInterval = 20

    /// Off the main thread, which hears the engine's answer meanwhile.
    func encode(_ order: MCPPictureOrder, _ image: Data) -> Data? {
        guard !Thread.isMainThread, let what = try? JSONEncoder().encode(order) else { return nil }
        let id = UUID(), came = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var made: Data?
        lock.withLock { waiting[id] = { made = $0; came.signal() } }
        let text = String(decoding: what, as: UTF8.self) + "\n" + image.base64EncodedString()
        DispatchQueue.main.async { MainActor.assumeIsolated { Shared.running?.tellEngine("agentPicture", id: id, text: text) } }
        guard came.wait(timeout: .now() + Self.limit) == .success else {
            lock.withLock { waiting[id] = nil }
            return nil
        }
        return made
    }
    func answered(_ id: UUID, _ picture: String?) { lock.withLock { waiting.removeValue(forKey: id) }?(picture.flatMap { Data(base64Encoded: $0) }) }
}

extension MCPPage {
    /// The Mac's, by the engine: `crop` in `viewportSize`'s CSS pixels, then scaled to `size`, or left at its own pixels.
    nonisolated static func encode(_ image: Data, size: CGSize?, format: MCPScreenshot.Format, crop: CGRect? = nil, viewportSize: CGSize? = nil) -> Data? {
        guard let order = MCPPictureOrder(size: size, format: format, crop: crop, viewport: viewportSize) else { return nil }
        return AgentPictures.shared.encode(order, image)
    }
}
#endif
