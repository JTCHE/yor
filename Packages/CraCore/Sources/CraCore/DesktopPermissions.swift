import Foundation

/// The pages' permission requests on Windows and Linux. The engine passes each on as its page makes it; the window asks
/// one at a time, for the tab it shows, and a request waits while its tab is behind (PermissionAsk).
public struct DesktopPermissions: Sendable {
    public struct Ask: Equatable, Sendable {
        /// The engine's number for it.
        public var id: Int
        public var tab: UUID
        public var origin: String
        /// PermissionPrompt's bits.
        public var kinds: UInt
        public init(id: Int, tab: UUID, origin: String, kinds: UInt) {
            self.id = id
            self.tab = tab
            self.origin = origin
            self.kinds = kinds
        }

        /// In the popover under the address field, and in the card over the page when the sidebar is hidden.
        public var question: String { PermissionPrompt.question(origin: origin, kinds: kinds) }
        public var message: String { PermissionPrompt.message(origin: origin, kinds: kinds) }
        public var symbol: String { PermissionPrompt.symbol(kinds: kinds) }
    }

    public private(set) var asks: [Ask] = []
    public init() {}

    public mutating func add(_ ask: Ask) {
        asks.removeAll { $0.id == ask.id }
        asks.append(ask)
    }

    /// Answered, or dropped by its page. False when it was gone already.
    @discardableResult
    public mutating func remove(_ id: Int) -> Bool {
        guard let at = asks.firstIndex(where: { $0.id == id }) else { return false }
        asks.remove(at: at)
        return true
    }

    /// The request the window asks now.
    public func asking(shownTab: UUID?) -> Ask? {
        asks.first { !PermissionAsk.waits(tabShown: $0.tab == shownTab, sheetUp: false) }
    }
}
