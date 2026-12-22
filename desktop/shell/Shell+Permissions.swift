import CraCore
import Foundation

/// What the interface draws of a page's permission request (UI/Windows/PermissionPopover.swift).
struct PermissionState: Encodable, Equatable {
    var n: Int
    var question: String
    var message: String
    var symbol: String
}

extension Shell {
    var permissionState: PermissionState? {
        permissions.asking(shownTab: shownPage).map { .init(n: $0.id, question: $0.question, message: $0.message, symbol: $0.symbol) }
    }

    func run(permission command: ShellCommand) -> Bool {
        guard let n = command.n else { return false }
        switch command.do {
        // From the engine: `id`'s page asks `x`, PermissionPrompt's bits, for `url`; or asks no more.
        case .permissionAsked:
            guard let tab = command.id, peeks[tab] != nil || littlePage?.id == tab || store.item(tab)?.isTab == true, let origin = command.url, let kinds = command.x else { return false }
            permissions.add(.init(id: n, tab: tab, origin: origin, kinds: UInt(kinds)))
        case .permissionWithdrawn: return permissions.remove(n)
        // From the interface: Allow (`on`), or Not Now.
        case .permission:
            guard let allow = command.on, permissions.remove(n) else { return false }
            order(allow ? "allowPermission" : "denyPermission", n: n)
        default: return false
        }
        return true
    }
}
