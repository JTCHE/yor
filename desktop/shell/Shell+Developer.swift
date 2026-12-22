import CraCore
import Foundation

/// Developer Mode (Arc's, GitHub #42), by site: its bar over the page, its address edited where it is, its extensions'
/// list, and how the site refreshes.
struct DeveloperExtensionsState: Encodable {
    var profile: String
    var tiles: [DesktopExtensions.Tile]
}

extension Shell {
    func isDeveloper(_ item: SidebarItem?) -> Bool {
        guard let item, !item.isEmptyTab, let url = item.tab?.url else { return false }
        return store.settings.isDeveloperMode(url: url)
    }

    /// Whether `item`'s page has a bar when it is shown alone.
    func hasBar(_ item: SidebarItem?) -> Bool {
        store.settings.showsBar(above: item.flatMap { $0.isEmptyTab ? nil : $0.tab?.url })
    }

    func developerBar(of item: SidebarItem, focused: Bool, inSplit: Bool, pinned: [String]) -> DesktopPaneBar {
        let url = item.tab?.url ?? ""
        return DesktopPaneBar(developer: url, draft: DeveloperAddressEdit.kept(addressDraft, tabID: item.id, url: url)?.text,
                              accent: store.focusedSpace.theme.accentSource(systemDark: shownDark), inSplit: inSplit, sidebarVisible: sidebarVisible,
                              focused: focused, pinned: pinned, reader: shared.reader.button(item.id).shown(store.settings.showReaderButton), offers: offers)
    }

    /// Before each state is told: what was typed on a bar goes with the tab that is left, and with its page.
    func settleDeveloper() {
        guard let draft = addressDraft else { return }
        let shown = store.selectedTabID.map(store.paneTabIDs) ?? []
        if !shown.contains(draft.tabID) || DeveloperAddressEdit.kept(draft, tabID: draft.tabID, url: store.item(draft.tabID)?.tab?.url ?? "") == nil { addressDraft = nil }
    }

    private func keepDraft(_ text: String, after ending: DeveloperAddressEdit.Ending, on id: UUID?) {
        guard let id, let url = store.item(id)?.tab?.url else { return }
        addressDraft = DeveloperAddressEdit.draft(after: ending, text: text, tabID: id, url: url, shownURL: DeveloperBarAddress.displayURL(url))
    }

    /// The suggestions over the bar closed (MainWindowController.hideCommandPanel).
    func developerBarClosed() {
        guard let id = barDeveloper else { return }
        barDeveloper = nil
        keepDraft(commandBar.query, after: commandBar.closing == .pick ? .commit : commandBar.closingByEscape ? .cancel : .blur, on: id)
    }

    /// What its buttons do besides an ordinary bar's; the page `id` has the focus.
    func act(developer name: String, _ rest: String?, onPane id: UUID) -> Bool {
        switch name {
        case "networkPanel": order("networkPanel", id: id)
        case "jsConsole", "inspectElement", "capturePage", "capturePortrait":
            guard offers(name) else { return false }
            perform(name)
        case "extensions":
            siteControls.toggle()
            developerExtensions = siteControls
        // The first change to the address: the suggestions drop under it, the text and the caret going on in their field.
        case "typed":
            guard let rest, let at = rest.firstIndex(of: ":"), let caret = Int(rest[..<at]), isDeveloper(store.item(id)) else { return false }
            openBar(.editURL)
            guard commandBar.isOpen, barDeveloper != nil else { return false }
            commandBar.typeIn(String(rest[rest.index(after: at)...]), caret: caret)
        default: return false
        }
        return true
    }

    var developerExtensionsState: DeveloperExtensionsState? {
        guard siteControls, developerExtensions else { return nil }
        return .init(profile: store.profileName(store.profileID(space: store.focusedSpaceID)),
                     tiles: DeveloperExtensionsList.order(extensions.tiles, name: \.name))
    }

    // MARK: How the site refreshes (#942)

    /// Whether ↻ and Ctrl+R leave the cache aside on the page of `id`.
    func refreshesWithoutCache(_ id: UUID?) -> Bool {
        id.flatMap { store.item($0)?.tab?.url }.map(store.settings.refreshesIgnoringCache) ?? false
    }

    /// Reload or Refresh (Ignore Cache) picked in the ⌄ after the sidebar's ↻: the site keeps to it.
    func refresh(as action: String) -> Bool {
        guard ["reload", "hardReload"].contains(action), let id = store.selectedTabID, isDeveloper(store.item(id)), let url = store.item(id)?.tab?.url else { return false }
        store.settings.setRefreshIgnoresCache(action == "hardReload", url: url)
        perform(action)
        return true
    }
}
