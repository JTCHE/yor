import Foundation

/// A live folder on Windows and Linux: its row, the line in an empty one and its menu, as the Mac's sidebar has them
/// (SidebarMenus.swift, SpaceListView.liveStatus). The interface draws them.
public enum DesktopLiveFolder {
    /// What a menu's row does; `name` and `value` go with it.
    public enum Action: String, Codable, Sendable {
        case refresh, open
        /// `value`: seconds.
        case interval
        /// `name`: the filter's or the repository's.
        case filter, repository
        /// `name`: the group's; `value`: the choice's.
        case option
        case signInRequired
        /// The menu's own last rows.
        case copyLinks, delete
        /// A space's Live Folders ▸ row: `name` is the plugin's.
        case add
    }

    public struct Item: Encodable, Equatable, Sendable {
        public var title: String
        public var action: Action?
        public var name: String?
        public var value: String?
        /// The folder it is about, in a space's menu.
        public var id: UUID?
        public var on: Bool?
        public var off: Bool?
        /// Text alone.
        public var note: Bool?
        /// A submenu's groups, a line between two.
        public var under: [[Item]]?

        public init(_ title: String, _ action: Action? = nil, name: String? = nil, value: String? = nil, id: UUID? = nil, on: Bool = false, off: Bool = false,
                    under: [[Item]]? = nil) {
            (self.title, self.action, self.name, self.value, self.id, self.under) = (title, action, name, value, id, under)
            self.on = on ? true : nil
            self.off = off ? true : nil
        }

        public static func note(_ title: String) -> Item {
            var item = Item(title)
            item.note = true
            return item
        }
    }

    /// The first submenu of the folder's menu (`menuTitle`). `updated`: LiveFolderText.lastUpdate. `repositories`: the store's.
    public static func menu(_ live: LiveFolderData, presentation: LiveFolderPluginPresentation?, refreshing: Bool, updated: String, repositories: [String],
                            defaultInterval: TimeInterval) -> [[Item]] {
        let plugin = live.plugin
        var top = [Item.note(refreshing ? L10n.tr("Updating…") : updated)]
        if let detail = plugin?.detailLabel { top.append(.note(L10n.lookup(detail))) }
        if let intervals = presentation?.refreshIntervals, !intervals.isEmpty {
            let current = live.effectiveRefreshInterval(default: presentation?.defaultRefreshInterval ?? defaultInterval)
            top.append(Item(L10n.tr("Fetch Interval"), under: [intervals.map {
                Item(LiveFolderRefreshInterval.title(for: $0), .interval, value: String($0), on: abs(current - $0) < 1)
            }]))
        }
        top.append(Item(L10n.tr("Refresh"), .refresh))
        var groups = [top]
        groups.append((presentation?.filters ?? []).map { Item(L10n.lookup($0.title), .filter, name: $0.id, on: plugin?.filters.contains($0.id) == true) })
        groups.append((presentation?.optionGroups ?? []).map { group in
            let selected = plugin?.selectedOption(for: group)
            return Item(L10n.lookup(group.title), under: [group.choices.map { Item(L10n.lookup($0.title), .option, name: group.id, value: $0.id, on: $0.id == selected) }])
        })
        if !repositories.isEmpty, let shown = presentation?.groups {
            groups.append([Item(L10n.lookup(shown.title), under: [[.note(L10n.lookup(shown.description))], repositories.map {
                Item($0, .repository, name: $0, on: !live.filter.isRepositoryHidden($0))
            }])])
        }
        if let toggle = presentation?.signInSwitch, let plugin,
           !plugin.signInRequired || plugin.snapshot?.warning != nil || plugin.snapshot?.actions.isEmpty == false {
            groups.append([Item(L10n.lookup(toggle.title), under: [(toggle.note.map { [.note(L10n.lookup($0))] } ?? []) + [Item(L10n.lookup(toggle.item), .signInRequired, on: plugin.signInRequired)]])])
        }
        if live.lastError == .notSignedIn, let signIn = plugin?.signIn {
            groups.append([Item(L10n.lookup(signIn.title), .open, value: signIn.url)])
        } else if let plugin, !plugin.heldBackActions.isEmpty {
            groups.append((plugin.snapshot?.actionMessage.map { [.note(L10n.lookup($0))] } ?? []) + plugin.heldBackActions.map { Item(action($0.title), .open, value: $0.url) })
        }
        return groups.filter { !$0.isEmpty }
    }

    /// What a held back action says: a line of its plugin's, or GitHub's, with the organization in its middle.
    static func action(_ title: String) -> String {
        organization(signingInBy: title).map { L10n.tr("Sign In to \($0) with SSO…") } ?? L10n.lookup(title)
    }

    static func organization(signingInBy title: String) -> String? {
        let lead = "Sign In to ", tail = " with SSO…"
        guard title.hasPrefix(lead), title.hasSuffix(tail), title.count > lead.count + tail.count else { return nil }
        return String(title.dropFirst(lead.count).dropLast(tail.count))
    }

    /// The line inside an open live folder with no tabs, and where a click on it goes.
    public struct Status: Encodable, Equatable, Sendable {
        public var text: String
        public var url: String?
        public init(text: String, url: String? = nil) { (self.text, self.url) = (text, url) }
    }

    public static func status(_ live: LiveFolderData, hasTabs: Bool) -> Status? {
        guard !hasTabs, let plugin = live.plugin else { return nil }
        if live.lastError == .notSignedIn, let text = plugin.signInWarning { return .init(text: L10n.lookup(text), url: plugin.signIn?.url) }
        if live.lastError != nil, let text = plugin.failureText { return .init(text: L10n.lookup(text), url: plugin.failureURL) }
        if let text = plugin.heldBackWarning { return .init(text: L10n.lookup(text), url: plugin.heldBackActions.first?.url) }
        guard live.lastFetch != nil, let text = plugin.emptyText else { return nil }
        return .init(text: L10n.lookup(text))
    }

    /// A kind of live folder, and the space's folders of it.
    public struct Kind {
        public var id: String
        public var name: String
        /// It asks for an address, so a space can have several.
        public var asks: Bool
        public var folders: [(id: UUID, label: String?)]
        public init(id: String, name: String, asks: Bool, folders: [(id: UUID, label: String?)]) {
            (self.id, self.name, self.asks, self.folders) = (id, name, asks, folders)
        }
    }

    /// A space's Live Folders ▸ (SidebarMenus.addLiveFolderPlugins): a checked one asks to be deleted. `standalone`: an
    /// incognito or Blank Window's space, which takes none.
    public static func kinds(_ kinds: [Kind], standalone: Bool) -> [Item] {
        kinds.sorted { $0.name < $1.name }.flatMap { kind -> [Item] in
            let folders = kind.folders.sorted { ($0.label ?? "") < ($1.label ?? "") }
            guard kind.asks else {
                return [folders.first.map { Item(kind.name, .delete, id: $0.id, on: true, off: standalone) } ?? Item(kind.name, .add, name: kind.id, off: standalone)]
            }
            return folders.map { Item($0.label ?? kind.name, .delete, id: $0.id, on: true) } + [Item(kind.name + "…", .add, name: kind.id, off: standalone)]
        }
    }

    /// Copy All Links as Markdown.
    public static func markdown(_ links: [(title: String, url: String)]) -> String {
        links.map { "- " + CleanURL.markdown(title: $0.title, url: $0.url) }.joined(separator: "\n")
    }
}

extension DesktopDialog {
    /// SidebarMenus.confirmDeleteLiveFolder.
    public static func deleteLiveFolder(_ title: String?) -> DesktopDialog {
        .init(title: L10n.tr("Delete your \(title ?? L10n.tr("Pull Requests")) Live Folder?"), message: L10n.tr("You can restore this folder at any time by right-clicking the sidebar."),
              actions: [DialogAction(L10n.tr("Delete Folder"), role: .destructive), .cancel])
    }

    /// SidebarMenus.addPluginFolder: the address a new one reads.
    public static func addLiveFolder(_ setup: LiveFolderPluginPresentation.Setup) -> DesktopDialog {
        .init(title: L10n.lookup(setup.title), message: L10n.lookup(setup.message), actions: [DialogAction(L10n.tr("Add Folder")), .cancel], icon: .none, input: "", placeholder: setup.placeholder,
              buttonSpacing: 30, width: 496, buttonOutset: 0)
    }

    public static func liveFolderAddress(refusedBy setup: LiveFolderPluginPresentation.Setup) -> DesktopDialog {
        .init(title: L10n.lookup(setup.invalidTitle), message: L10n.lookup(setup.invalidMessage))
    }

    public static func liveFolderFailed(_ why: String) -> DesktopDialog { .init(title: L10n.tr("Could not add live folder"), message: why) }
}
