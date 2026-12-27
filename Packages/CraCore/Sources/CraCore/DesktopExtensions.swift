import Foundation

/// The Site Control Center on Windows and Linux (UI/SiteControlCenter.swift): the profile's extensions as the engine
/// reports them for the shown page, their order and pins, the "…" menu, and the picker its shortcut opens.
public struct DesktopExtensions: Sendable {
    /// The one profile's folder, which PinnedExtensions keeps its pins by.
    public static let profile = "Default"
    public static let webStore = "https://chromewebstore.google.com/category/extensions"
    public static let managePage = "chrome://extensions", shortcutsPage = "chrome://extensions/shortcuts"

    /// An extension that is turned on, as the engine tells it.
    public struct Report: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        /// Its button for the page, badge included: a PNG in base64.
        public var icon: String?
        public var options: Bool
        public var fromWebStore: Bool
        /// Its own rows for the menu of its button, a line for one with no title; and its access to the page's site, none when it asks for none.
        public var items: [OwnItem]?
        public var access: Access?
        public init(id: String, name: String, icon: String? = nil, options: Bool = false, fromWebStore: Bool = false, items: [OwnItem]? = nil, access: Access? = nil) {
            self.items = items
            self.access = access
            self.id = id
            self.name = name
            self.icon = icon
            self.options = options
            self.fromWebStore = fromWebStore
        }
    }

    public struct OwnItem: Codable, Equatable, Sendable {
        public var id: String?
        public var title: String?
        public var on: Bool?
        public var off: Bool?
        public var under: [OwnItem]?
        public init(id: String? = nil, title: String? = nil, on: Bool? = nil, off: Bool? = nil, under: [OwnItem]? = nil) {
            (self.id, self.title, self.on, self.off, self.under) = (id, title, on, off, under)
        }
    }

    public struct Access: Codable, Equatable, Sendable {
        public var cantAccess: Bool?
        public var site: String?
        public var current: String?
        public var enabled: [String]?
        public init(cantAccess: Bool? = nil, site: String? = nil, current: String? = nil, enabled: [String]? = nil) {
            (self.cantAccess, self.site, self.current, self.enabled) = (cantAccess, site, current, enabled)
        }
        var line: ExtensionSiteAccess? {
            if cantAccess == true { return .cantAccess }
            return site.map { .choices(site: $0, current: current.flatMap(ExtensionSiteAccess.Choice.init), enabled: Set((enabled ?? []).compactMap(ExtensionSiteAccess.Choice.init))) }
        }
    }

    public struct MenuItem: Codable, Equatable, Sendable {
        /// What the row does, back to `act` with it; "" for a row that only says something.
        public var action: String
        public var title: String
        public var on: Bool?
        public var under: [[MenuItem]]?
        public init(action: String, title: String, on: Bool? = nil, under: [[MenuItem]]? = nil) { (self.action, self.title, self.on, self.under) = (action, title, on, under) }
    }

    /// What starts the action of one of the extension's own rows, and of a choice of its access.
    public static let ownAction = "item:", accessAction = "access:"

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
    /// Toolbar Icons ▸, by extension.
    public var icons: [String: DesktopExtensionIcon] = [:]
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
            return Tile(id: $0.id, name: $0.name, icon: $0.icon, pinned: pinned, ringed: $0.id == ringed, menu: Self.menu(for: $0, pinned: pinned, icon: icons[$0.id] ?? .init()))
        }
    }

    public mutating func togglePin(_ id: String) { pins.setPinned(id, !pins.isPinned(id, inProfile: Self.profile), inProfile: Self.profile) }

    /// A pinned one dragged to another's place, or a step with Alt+Left and Alt+Right (ExtensionStore.movePinned). False: nothing moved.
    public mutating func movePin(_ id: String, onto target: String) -> Bool { pins.move(id, onto: target, inProfile: Self.profile) }

    /// The command bar's extensions: every one that is on, for the page shown.
    public var commands: [ExtensionCommand.Item] { reports.map { .init(extensionID: $0.id, name: $0.name, enabled: true) } }

    private static func own(_ items: [OwnItem]) -> [[MenuItem]] {
        var groups: [[MenuItem]] = [[]]
        for item in items {
            guard let id = item.id, let title = item.title else {
                groups.append([])
                continue
            }
            groups[groups.count - 1].append(.init(action: item.off == true ? "" : ownAction + id, title: title, on: item.on, under: item.under.map(own)))
        }
        return groups.filter { !$0.isEmpty }
    }

    private static func line(_ access: ExtensionSiteAccess) -> MenuItem {
        guard access != .cantAccess else { return .init(action: "", title: access.title) }
        let choices = access.rows.split(whereSeparator: \.isSeparator).map { $0.map { row in
            MenuItem(action: !row.enabled ? "" : row.choice.map { accessAction + $0.rawValue } ?? "learnMore", title: row.title, on: row.checked ? true : nil)
        } }
        return .init(action: "", title: access.title, under: choices)
    }

    /// ExtensionActionMenu's rows.
    static func menu(for it: Report, pinned: Bool, icon: DesktopExtensionIcon = .init()) -> [[MenuItem]] {
        var groups: [[MenuItem]] = [[]]
        for row in ExtensionActionMenu.rows(name: it.name, hasOptions: it.options, fromWebStore: it.fromWebStore, pinned: pinned) {
            let action: String
            switch row {
            case .separator:
                groups.append([])
                continue
            // Each with a line under it.
            case .ownItems:
                groups.insert(contentsOf: own(it.items ?? []), at: groups.count - 1)
                continue
            case .siteAccess:
                if let access = it.access?.line { groups.insert([line(access)], at: groups.count - 1) }
                continue
            case .icon:
                groups[groups.count - 1].append(.init(action: "", title: row.title, under: icon.menu))
                continue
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
        case "learnMore": ExtensionSiteAccess.learnMorePage
        default: nil
        }
    }

    /// The "…" menu. New Boost… is off without a page that takes a boost.
    public static func more(boosts: Bool) -> [[MenuItem]] {
        SiteMoreMenu.groups.map { $0.map { .init(action: $0 == .newBoost && !boosts ? "" : "\($0)", title: $0.title) } }
    }
}
