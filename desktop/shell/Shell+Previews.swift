import CraCore
import Foundation

/// What a rest on a row of the sidebar shows: a closed folder's tabs (FolderPreviewController).
extension Shell {
    var folderPreviewState: DesktopFolderPreview? {
        guard let id = folderPreview, let folder = store.item(id) else { return nil }
        return DesktopFolderPreview(folder: folder, expanded: store.isExpanded(id), items: store.tabs(under: id), cards: store.settings.folderCards, split: store.splitContaining)
    }

    func run(folderPreview command: ShellCommand) -> Bool {
        switch command.title {
        case "open":
            guard let id = command.id, store.settings.folderPreviews, store.item(id)?.isFolder == true, store.spaceID(ofItem: id) == store.focusedSpaceID else { return false }
            let before = folderPreview
            folderPreview = id
            guard folderPreviewState != nil else {
                folderPreview = before
                return false
            }
            // Its field has the keys at once; they go back to the page that had them.
            if before == nil { previewTookKeys = command.on == true }
            order("focusInterface")
        case "duplicate":
            guard let id = command.id, let copy = store.item(id)?.isSplit == true ? store.duplicateSplit(id, window: window) : store.duplicateTab(id) else { return false }
            closeFolderPreview()
            if let shown = copy.isSplit ? copy.split?.focusTabID ?? copy.children.first : copy.id { store.selectTab(shown) }
        // A split's, one address a line.
        case "copyLinks":
            guard let id = command.id, let split = store.item(id), split.isSplit else { return false }
            order("copy", text: CleanURL.links(split.children.compactMap { store.item($0)?.tab?.url }.filter { !$0.isEmpty }))
        case "close": closeFolderPreview(keys: command.on != false)
        default: return false
        }
        return true
    }

    /// `keys`: false when something else takes them.
    func closeFolderPreview(keys: Bool = true) {
        guard folderPreview != nil else { return }
        folderPreview = nil
        if keys, previewTookKeys { order("focusPage") }
        previewTookKeys = false
    }

    /// The colour of a space's front page, which its sidebar takes with "Sidebar follows the page" (MainWindowController.syncPageTint).
    /// It keeps the page's before while the next one's isn't known; an empty space or a blank tab has none to wait for.
    func pageTint(of space: UUID) -> String? {
        var fronts: [UUID: (reported: String?, remembered: String?)] = [:]
        if let tab = store.selectedTabID(in: space), let item = store.item(tab), item.isTab, !item.isEmptyTab { fronts[space] = (pageNavs[tab]?.colour, item.tab?.themeColor) }
        let tint = PageTint.colors(enabled: store.settings.sidebarFollowsPage, fronts: fronts, keeping: pageTints)[space]
        pageTints[space] = tint
        return tint
    }

    /// The favorite's dot, on any of its pages (FavoriteBadge).
    func unreadBadge(_ item: SidebarItem) -> FavoriteBadge.App? {
        guard store.isFavorite(item.id) else { return nil }
        let panes = item.isSplit ? item.children.compactMap { store.item($0)?.tab } : [item.tab].compactMap(\.self)
        return FavoriteBadge.badge(pages: panes.map { ($0.url, $0.savedTitle) }, offHosts: store.settings.favoriteBadgeOffHosts ?? [])
    }

    /// Its menu's ✓Show Unread Badge, on a site that has one: whether it is on.
    func badges(_ item: SidebarItem) -> Bool? {
        guard store.isFavorite(item.id), let url = item.tab?.url, FavoriteBadge.app(for: url) != nil, let host = FavoriteBadge.host(of: url) else { return nil }
        return store.settings.showsFavoriteBadge(host: host)
    }
}
