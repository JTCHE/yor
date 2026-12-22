import Foundation

/// The Site Control Center on Windows and Linux (UI/SiteControlCenter.swift): the profile's extensions as the engine
/// reports them for the shown page, their order and pins, the "…" menu, and the picker its shortcut opens.
public struct DesktopExtensions: Sendable {
    /// The one profile's folder, which PinnedExtensions keeps its pins by.
    public static let profile = "Default"
    public static let webStore = "https://chromewebstore.google.com/category/extensions"
    public static let managePage = "chrome://extensions"

    /// An extension that is turned on, as the engine tells it.
    public struct Report: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        /// Its button for the page, badge included: a PNG in base64.
        public var icon: String?
        public var options: Bool
        public var fromWebStore: Bool
        public init(id: String, name: String, icon: String? = nil, options: Bool = false, fromWebStore: Bool = false) {
            self.id = id
            self.name = name
            self.icon = icon
            self.options = options
            self.fromWebStore = fromWebStore
        }
    }

    public struct MenuItem: Codable, Equatable, Sendable {
        /// What the row does, back to `act` with it; "" for a row that only says something.
        public var action: String
        public var title: String
    }

    public struct Tile: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var icon: String?
        public var pinned: Bool
        public var ringed: Bool
        public var menu: [[MenuItem]]
    }

    public var reports: [Report] = []
    public var pins: PinnedExtensions
    /// While the shortcut's modifier is held since it opened the Site Control Center.
    public var picker: ExtensionPicker?

    public init(pins: PinnedExtensions = .init()) { self.pins = pins }

    public var ordered: [Report] { pins.menuOrder(reports, inProfile: Self.profile, id: \.id, name: \.name) }

    public var picked: String? {
        let all = ordered
        return picker?.picked(among: all.count).map { all[$0].id }
    }

    public var tiles: [Tile] {
        let ringed = picked
        return ordered.map {
            let pinned = pins.isPinned($0.id, inProfile: Self.profile)
            return Tile(id: $0.id, name: $0.name, icon: $0.icon, pinned: pinned, ringed: $0.id == ringed, menu: Self.menu(for: $0, pinned: pinned))
        }
    }

    public mutating func togglePin(_ id: String) { pins.setPinned(id, !pins.isPinned(id, inProfile: Self.profile), inProfile: Self.profile) }

    /// ExtensionActionMenu's rows, but for those the engine doesn't tell yet (the extension's own items, its site access)
    /// and the Mac's icon choices.
    static func menu(for it: Report, pinned: Bool) -> [[MenuItem]] {
        var groups: [[MenuItem]] = [[]]
        for row in ExtensionActionMenu.rows(name: it.name, hasOptions: it.options, fromWebStore: it.fromWebStore, pinned: pinned) {
            let action: String
            switch row {
            case .separator:
                groups.append([])
                continue
            case .ownItems, .siteAccess, .icon: continue
            case .name(_, let opens): action = opens ? "store" : ""
            case .options: action = "options"
            case .remove: action = "remove"
            case .pin, .unpin: action = "pin"
            case .manage: action = "manage"
            case .webPermissions: action = "permissions"
            }
            groups[groups.count - 1].append(.init(action: action, title: row.title))
        }
        return groups.filter { !$0.isEmpty }
    }

    /// The page a menu's row opens, nil for one that does something else.
    public static func page(_ action: String, id: String) -> String? {
        switch action {
        case "store": ExtensionActionMenu.webStorePage(id: id)
        case "manage": ExtensionActionMenu.managePage(id: id)
        case "permissions": ExtensionActionMenu.webPermissionsPage(id: id)
        default: nil
        }
    }

    /// The "…" menu, without boosts, which this app doesn't have yet.
    public static let more: [[MenuItem]] = SiteMoreMenu.groups.map { group in
        group.filter { $0 != .manageBoosts && $0 != .newBoost }.map { .init(action: "\($0)", title: $0.title) }
    }.filter { !$0.isEmpty }
}
