import Foundation

/// A window's extension side panels on Windows and Linux (ExtensionSidePanelController): the engine says what an extension
/// asked for, a panel for one tab or for all of them, and keeps the page of each one here; the interface draws the card of the
/// one on screen and says where its page goes.
public struct DesktopSidePanels: Equatable, Sendable {
    /// What the engine told with a request.
    public struct Ask: Equatable, Sendable {
        public var request: ExtensionSidePanelRequest
        public var name: String
        public var icon: String?
        /// The extension's panel for every tab: none was set for this one.
        public var everyTab: Bool
        public init(_ request: ExtensionSidePanelRequest, name: String, icon: String? = nil, everyTab: Bool) {
            (self.request, self.name, self.icon, self.everyTab) = (request, name, icon, everyTab)
        }
    }

    /// One whose page the engine keeps.
    public struct Page: Codable, Equatable, Sendable {
        /// The tab it is for; "window": all.
        public var key: String
        public var `extension`: String
        public var profile: String
        public var url: String
    }

    /// The one on screen, for the interface.
    public struct Shown: Codable, Equatable, Sendable {
        public var key: String
        public var name: String
        public var icon: String?
        public var width: Double
        /// What the pages need beside it (ExtensionSidePanelWidth.pageMinimum).
        public var pages: Double
    }

    public private(set) var panels = ExtensionSidePanels()
    private var faces: [String: Face] = [:]
    private struct Face: Equatable, Sendable { var name: String; var icon: String? }

    public init() {}

    public static func key(_ slot: ExtensionSidePanelSlot) -> String {
        switch slot {
        case .window: "window"
        case .tab(let id): id.uuidString
        }
    }
    private static func slot(_ key: String) -> ExtensionSidePanelSlot? { key == "window" ? .window : UUID(uuidString: key).map(ExtensionSidePanelSlot.tab) }

    /// False when it names a page that isn't the extension's own.
    @discardableResult
    public mutating func take(_ ask: Ask, tab: UUID?, split: [UUID]) -> Bool {
        let request = ask.request
        guard request.kind == .close || URL(string: request.url).map({ $0.scheme == "chrome-extension" && $0.host == request.extensionID }) == true else { return false }
        if case .show(let slot, _) = panels.apply(request, tab: tab, split: split) {
            faces[request.extensionID] = Face(name: ask.name, icon: ask.icon)
            if ask.everyTab { panels.moveToWindow(from: slot) }
        }
        return true
    }

    /// The panel's own close button, or its page's window.close().
    public mutating func close(_ key: String) -> Bool {
        guard let slot = Self.slot(key) else { return false }
        return panels.remove(slot) != nil
    }

    /// The extension is off, gone, or has turned its panel off (in every tab).
    public mutating func drop(_ extensionID: String, profile: String) {
        for (slot, state) in panels.panels where state.extensionID == extensionID && state.profile == profile { panels.remove(slot) }
    }

    /// A panel goes with its tab, and with that tab's page.
    public mutating func keep(_ stays: (UUID) -> Bool) {
        for tab in panels.tabs where !stays(tab) { panels.remove(.tab(tab)) }
    }

    /// `columns`: how many panes are side by side.
    public func shown(for tab: UUID?, split: [UUID], width: Double?, gap: Double, paneMinimum: Double, columns: Int) -> Shown? {
        guard let slot = panels.shownSlot(for: tab, split: split), let state = panels[slot] else { return nil }
        let face = faces[state.extensionID]
        return Shown(key: Self.key(slot), name: face?.name ?? "", icon: face?.icon, width: width ?? ExtensionSidePanelWidth.initial,
                     pages: ExtensionSidePanelWidth.pageMinimum(panes: columns, paneMinimum: paneMinimum, gap: gap))
    }

    public var pages: [Page] {
        panels.panels.map { Page(key: Self.key($0.key), extension: $0.value.extensionID, profile: $0.value.profile, url: $0.value.url) }.sorted { $0.key < $1.key }
    }
}
