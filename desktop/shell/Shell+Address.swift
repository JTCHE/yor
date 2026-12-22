import CraCore
import Foundation

/// A click on an address: edited where it is drawn, or the command bar hanging from it (SidebarAddressEdit, SidebarAddressPanel, ToolbarAddressPanel).
extension Shell {
    /// Where the command bar hangs from; nil for the one centred in the window.
    enum BarOver: String, Encodable { case sidebar, toolbar }

    /// The open tab's whole address, while a click on it in the sidebar edits it in place. A Peek's opens the bar.
    var editAddress: String? {
        guard shownPeek == nil, let tab = store.selectedTab, !tab.isEmptyTab, let url = tab.tab?.url,
              SidebarAddressEdit.click(editInPlace: store.settings.editAddressInPlace, hasTab: true) == .editInPlace else { return nil }
        return ChromePageAddress.display(url)
    }

    /// The same in a pane's bar.
    func editAddress(of item: SidebarItem) -> String? {
        guard !item.isEmptyTab, let url = item.tab?.url,
              SidebarAddressEdit.toolbarClick(developer: isDeveloper(item), editInPlace: store.settings.editAddressInPlace,
                                              suggestionsUnder: store.settings.suggestionsUnderToolbarAddress, hasTab: true) == .editInPlace else { return nil }
        return ChromePageAddress.display(url)
    }

    /// `id` and what was typed in its place; without them, a click on the sidebar's address.
    func run(address command: ShellCommand) -> Bool {
        guard let id = command.id else {
            openBar(store.selectedTab.map { !$0.isEmptyTab } == true ? .editURL : .newTab, fromSidebar: true)
            return true
        }
        guard let typed = command.title, let tab = store.item(id)?.tab else { return false }
        // The developer bar's loads in its own tab, a pinned one's too, and Escape takes back what was left there.
        let developer = isDeveloper(store.item(id))
        if developer { addressDraft = nil }
        switch SidebarAddressEdit.commit(typed: typed, currentURL: tab.url, pinned: store.isPinned(id) && !developer, typedHosts: store.typedHosts(profile: typingProfile),
                                         searchURL: commandBar.engine.searchURL) {
        case .none: break
        case .load(let url):
            typedIn(typed, url)
            load(url, in: id)
        case .newTab(let url):
            typedIn(typed, url)
            store.createTab(url: url, window: window, fresh: true)
        }
        order("focusPage")
        return true
    }

    private func typedIn(_ typed: String, _ url: String) {
        if store.isAddress(typed, profile: typingProfile) { store.recordTyped(url: url, profile: typingProfile) }
    }

    /// Refresh's right click ([ReloadMenuRows]).
    var reloadMenu: [[AppMenuRow]] {
        let checked = isDeveloper(store.selectedTab) && refreshesWithoutCache(store.selectedTabID) ? "hardReload" : "reload"
        return ReloadMenuRows.shown(developerMode: isDeveloper(store.selectedTab)).map { group in
            group.filter(offers).map { id in
                AppMenuRow(action: id, title: L10n.lookup(ReloadMenuRows.title(id) ?? bindings.action(id)?.name ?? id), keys: shortcut(id)?.display, on: id == checked ? true : nil)
            }
        }.filter { !$0.isEmpty }
    }
}
