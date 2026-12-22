import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

extension URLSession {
    /// `data(for:)` for a caller whose task may be cancelled. swift-corelibs-foundation (Windows, Linux) stops the process when
    /// the cancel meets the answer ("Trying to access a behaviour for a task that in not in the registry"), so there the
    /// request runs to its end, and the caller, which sees that it was cancelled, drops what comes.
    public func finishedData(for request: URLRequest) async throws -> (Data, URLResponse) {
        #if canImport(Darwin)
        try await data(for: request)
        #else
        // A task of its own: the caller's cancel doesn't reach it.
        try await Task.detached { try await self.data(for: request) }.value
        #endif
    }
}
