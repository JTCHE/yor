#if !canImport(Darwin)
/// Notify Me (Services/PageWatchCommand.swift) needs Apple Intelligence, so here it is offered nowhere, as on a Mac without it.
@MainActor
enum PageWatchCommand {
    static let id = "notifyMe"
    static func offered(url: String?, incognito: Bool) -> Bool { false }
}
#endif
