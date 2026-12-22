#if canImport(FoundationNetworking)
import CraCore
import Foundation
import FoundationNetworking
import Testing

/// Answers after a moment, and says when it was stopped before that.
private final class SlowSite: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var started = 0, stoppedEarly = 0, answered = 0
    private static let lock = NSLock()
    private var done = false
    static func count(_ change: () -> Void) { lock.lock(); change(); lock.unlock() }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "slow.example" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.count { Self.started += 1 }
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) { [self] in
            Self.count { done = true; Self.answered += 1 }
            client?.urlProtocol(self, didReceive: URLResponse(url: request.url!, mimeType: "text/plain", expectedContentLength: 5, textEncodingName: nil), cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("hello".utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }
    override func stopLoading() { Self.count { if !done { Self.stoppedEarly += 1 } } }
}

struct URLSessionLetFinishTests {
    /// The command bar drops a request with each key. URLSessionTask.cancel() that meets the answer stops the whole browser, so
    /// the drop must never become one.
    @Test(.bug(id: "crash-cancelled-request")) func aDroppedRequestIsNotCancelled() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SlowSite.self]
        let session = URLSession(configuration: configuration), request = URLRequest(url: try #require(URL(string: "http://slow.example/")))
        let asked = Task { try? await session.finishedData(for: request).0 }
        while SlowSite.started == 0 { try await Task.sleep(for: .milliseconds(5)) }
        asked.cancel()
        #expect(await asked.value == Data("hello".utf8))
        #expect(SlowSite.stoppedEarly == 0 && SlowSite.answered == 1)
    }
}
#endif
