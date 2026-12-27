import AppKit
import CraCore
import Foundation

/// The command bar as the interface draws it: the Mac's CommandBarController, told as JSON.
struct BarState: Encodable {
    struct Icon: Encodable { var emoji: String; var symbol: String?; var image: String?; var tinted: Bool? }
    struct Row: Encodable {
        var id: String
        /// command, search, page, tab, space
        var kind: String
        var title: String
        /// After the title, dimmer: "github.com".
        var detail: String
        var url: String?
        var symbol: String?
        /// The words at the row's end: "Switch to Tab", a shortcut.
        var trailing: String?
        /// The space "Focus on" goes to, in a pill.
        var pill: String?
        /// What a language says after it.
        var tail: String?
        /// The space the row is in or goes to, before its name.
        var space: Icon?
        /// An extension's own, a PNG in base64.
        var icon: String?
        var arrow: Bool
        var deletable: Bool
    }
    /// Text to put in the field when `version` changes.
    struct Push: Encodable { var version: Int; var text: String; var selected: Bool; /** Not at its end. */ var caret: Int? }
    var placeholder: String
    var query: String
    var push: Push
    var preview: String?
    var previewVersion: Int
    var completion: String?
    var selected: Int
    var rows: [Row]
    /// Places the panel is sized for.
    var places: Int
    /// The scope's name, in the pill before the field.
    var scope: String?
    var scopeLook: DesktopScopeLook?
    /// "Search YouTube", with Tab.
    var hint: String?
    /// Its keys, as their caps say.
    var hintTab: String?
    /// Space takes the hint too.
    var hintSpace: String?
    /// What is before the text (`CommandBarGlyph`): the page's icon while its address is untouched, a magnifier, or none: the row's.
    var lead: String?
    var leadURL: String?
    /// The selected row's fill, and the field's selected text's.
    var over: Shell.BarOver?
    /// The pane of a split whose address it is, or the empty one it fills: it opens over that pane's middle.
    var pane: UUID?
    var selection: String
    var fieldSelection: String
    /// The (i) at the field's end, and what it opens at the foot: "We talk to your search engine…" (SearchSuggestionsNotice).
    struct Notice: Encodable { var badge: String?; var fill: String?; var outline: String? }
    var notice: Notice?
    /// In Ctrl+Alt+N's card, opened in Light.
    var card: DesktopLittle.CardTones?
}

extension Shell {
    var barState: BarState? {
        let bar = commandBar
        guard bar.isOpen else { return nil }
        // The card keeps the appearance it opened in, as the page it opens does (#1178).
        let dark = (little?.isCard == true ? little?.openedDark : nil) ?? IncognitoLook.commandBarDark(incognito: incognito) ?? shownDark
        let theme = bar.theme ?? store.focusedSpace.theme.resolved(systemDark: shownDark), tones = CommandBarTones(theme: theme, dark: dark)
        let site: SiteSearch? = if case .site(let site)? = bar.scope { site } else { nil }
        let scoped = bar.scope.map { _ in DesktopScopeLook(siteColor: site?.color, isSite: site != nil, tones: tones, fills: store.settings.commandBarSiteColor, dark: dark) }
        let lead = barLead
        return BarState(placeholder: bar.placeholder, query: bar.query,
                        push: .init(version: bar.fieldTextVersion, text: bar.fieldText, selected: bar.fieldTextSelected, caret: bar.fieldTextCaret),
                        preview: bar.previewText, previewVersion: bar.previewVersion, completion: bar.result.inlineCompletion,
                        selected: bar.selectedIndex, rows: bar.result.items.enumerated().map { row($1, deletable: bar.canDelete(row: $0)) },
                        places: bar.rowPlaces, scope: bar.scope?.name, scopeLook: scoped, hint: bar.offeredScopeHint?.text, hintTab: bar.offeredScopeHint == nil ? nil : CommandBarScopeHint.tabKey, hintSpace: bar.offeredScopeHint?.showsSpace == true ? CommandBarScopeHint.spaceKey : nil, lead: lead.symbol, leadURL: lead.url, over: barOver, pane: barPane,
                        selection: scoped?.highlight ?? tones.selection.css, fieldSelection: scoped?.highlight ?? ArcThemeData.Color(tones.fieldSelection).css,
                        notice: bar.showsNoticeBanner ? .init(fill: DesktopPalette.css(tones.noticeButtonFill), outline: DesktopPalette.css(tones.noticeButtonOutline))
                            : bar.showsNoticeBadge && !isDeveloper(barOver == .toolbar ? store.selectedTab : nil) ? .init(badge: DesktopPalette.css(tones.badge)) : nil,
                        card: little?.cardTones(theme: theme, siteColor: site?.color))
    }

    /// The space and the tab this window shows.
    var shownNow: CommandBarClosing.Shown {
        let space = store.focusedSpaceID(window: window)
        return .init(space: space, tab: store.selectedTabID(in: space, window: window))
    }

    /// MainWindowController.closeCommandBarOverAnotherTab: another tab in front in the same space, however it came there, closes the bar.
    func settleBar() {
        guard commandBar.isOpen else { return underBar = nil }
        let now = shownNow
        if let before = underBar, before.opening == commandBar.openings, CommandBarClosing.closesBar(shownBefore: before.shown, now: now) {
            underBar = nil
            return commandBar.close()
        }
        underBar = (now, commandBar.openings)
    }

    /// MainWindowController.commandBarPaneOnScreen: none for a new tab's bar, and without a split.
    private var barPane: UUID? {
        guard little == nil, barOver == nil, commandBar.mode == .editURL || barEmptyPane != nil,
              let tab = store.selectedTabID, store.splitContaining(tab) != nil else { return nil }
        return tab
    }

    /// `CommandBarView`'s leading glyph. The interface has the icons: an address without one shows a globe there.
    private var barLead: (symbol: String?, url: String?) {
        let bar = commandBar, typed = bar.query.trimmingCharacters(in: .whitespaces)
        let previewing = bar.previewText != nil && bar.result.items.indices.contains(bar.selectedIndex)
        if let scope = bar.scope, scope != .actions { return ("magnifyingglass", nil) }
        if !previewing, typed.isEmpty || typed == bar.openedPrefill {
            return bar.mode == .editURL && bar.scope == nil && bar.openedPrefill != nil ? (nil, bar.openedPrefill) : ("magnifyingglass", nil)
        }
        return bar.result.items.isEmpty ? ("magnifyingglass", nil) : (nil, nil)
    }

    /// CommandBarRowView.show's words.
    private func row(_ s: Suggestion, deletable: Bool) -> BarState.Row {
        let space = s.spaceID.flatMap(store.space)
        var kind = "page", detail = ""
        switch s.kind {
        case .switchToTab: kind = "tab"
        case .search: kind = "search"
        case .command: kind = "command"
        case .switchSpace, .moveToSpace, .moveToFolder, .revealFolder: kind = "space"
        case .archived: detail = s.subtitle
        case .history, .navigate, .topDomain:
            let human = s.url.map(SuggestionEngine.humanURL) ?? ""
            if human.lowercased() != s.title.lowercased() { detail = human }
        }
        // The space of a tab in another one, of a folder and of an archived tab; "Switch to Tab" for one of this space.
        let named: Space? = switch s.kind {
        case .switchSpace, .moveToSpace: space
        case .switchToTab where s.spaceID != commandBar.focusedSpaceID, .moveToFolder, .archived where barOver != .sidebar: space
        default: nil
        }
        var trailing = s.tabID == nil ? s.pillName == nil ? s.trailing : nil : named?.title ?? L10n.tr("Switch to Tab")
        if case .command(let id) = s.kind { trailing = shortcut(id)?.display }
        let words = s.pillName == nil ? nil : CommandBarSpaceRow.words
        return BarState.Row(id: s.id, kind: kind, title: words?.lead ?? s.title, detail: detail, url: s.url,
                            symbol: s.symbol, trailing: trailing, pill: s.pillName, tail: words.flatMap { $0.tail.isEmpty ? nil : $0.tail }, space: named.map { .init(emoji: $0.emoji, symbol: $0.symbol, image: Self.picture($0.iconImage), tinted: $0.tintsIconImage ? true : nil) }, icon: icon(ofCommand: s.kind),
                            arrow: s.tabID != nil || s.id == "askChatGPT", deletable: deletable && s.tabID == nil)
    }

    func makeBar() {
        commandBar.onCommit = { [weak self] in self?.commit($0, typed: $1, mode: $2) }
        commandBar.currentPageURL = { [weak self] in self.flatMap { $0.shownURL.isEmpty ? nil : $0.shownURL } }
        commandBar.onNoticeSettings = { [weak self] in self?.open(settings: .profiles) }
        commandBar.onNoticeLearnMore = { [weak self] in self?.store.createTab(url: DesktopLinks.privacy) }
        commandBar.onClose = { [weak self] in self?.barClosed() }
        commandBar.onOpenInSplit = { [weak self] in self?.openInSplit($0, typed: $1) ?? false }
        commandBar.onOpenInBackground = { [weak self] in self?.openInBackground($0, typed: $1) ?? false }
    }

    /// MainWindowController.openCommandBar, for the bar centred in the window.
    /// `fromSidebar`: a click on its address, whose panel hangs there.
    /// `fromHome`: the home page's own box and keys ask for it.
    func openBar(_ mode: CommandBarMode, group: UUID? = nil, fromHome: Bool = false, fromSidebar: Bool = false) {
        // Settings ▸ General ▸ New tab opens ▸ Web Page (MainWindowController.openWebPageTab).
        if mode == .newTab, HomePage.newTab(opens: store.settings.newTabOpens, homeShown: false, forGroup: group != nil, standalone: store.isStandalone(window: window)) == .pageTab {
            commandBar.close()
            leaveLibrary()
            store.createTab(url: NewTabPage.address(typed: store.settings.newTabPageAddress), window: window)
            return
        }
        let onHome = !fromSidebar && homeTakes(mode, group: group, fromHome: fromHome)
        let tab = store.selectedTab, empty = tab?.isEmptyTab == true, peek = mode == .editURL ? shownPeek : nil
        let prefill = peek.map { ChromePageAddress.display($0.url) } ?? (mode == .editURL && !empty ? tab?.tab.map { ChromePageAddress.display($0.url) } : nil)
        commandBar.theme = store.focusedSpace.theme.resolved(systemDark: shownDark)
        commandBar.focusedSpaceID = store.focusedSpaceID
        let bars = peek == nil && !empty && tab != nil && !homeShown && hasBar(tab)
        let developer = bars && isDeveloper(tab)
        barOver = fromSidebar ? .sidebar : ToolbarAddressPanel.opens(editingURL: mode == .editURL, barShown: bars, developer: developer, enabled: store.settings.suggestionsUnderToolbarAddress) ? .toolbar : nil
        barDeveloper = developer && barOver == .toolbar ? tab?.id : nil
        barPeek = peek?.id
        barEmptyPane = empty ? store.selectedTabID : nil
        home.searches = onHome
        commandBar.quietUntilTyped = onHome
        commandBar.open(mode: mode == .editURL && peek == nil && (tab == nil || empty) ? .newTab : mode, prefill: prefill, group: group)
    }

    func run(bar command: ShellCommand) -> Bool {
        let bar = commandBar
        guard bar.isOpen else { return false }
        switch command.do {
        case .barQuery:
            guard let text = command.title else { return false }
            let before = bar.query
            if !bar.enterScopeBySpace(before: before, after: text, typed: true) { bar.update(query: text, allowCompletion: command.on ?? true) }
        case .barMove: bar.moveSelection(by: command.n ?? 1)
        case .barHover:
            NSEvent.mouseLocation = CGPoint(x: command.x ?? 0, y: command.y ?? 0)
            bar.hover(row: command.n ?? 0)
        case .barScrolled: bar.listScrolled()
        case .barPick:
            guard let n = command.n, bar.result.items.indices.contains(n) else { return false }
            bar.commit(bar.result.items[n])
        // `title`: "split" for Alt+Return.
        case .barReturn: if command.title == "split" { bar.commitInSplit() } else if command.on == true { bar.commitInBackground() } else { bar.commit() }
        // Tab: the scope it offers. False when there is none, and Tab keeps the completion.
        case .barTab: return bar.enterScope()
        case .barLeaveScope: bar.leaveScope()
        case .barEscape: if bar.scope != nil { bar.cancelScope() } else { bar.escape() }
        case .barDelete: return bar.delete(row: command.n)
        case .barClose: bar.close()
        case .barNotice:
            switch command.title {
            case "show" where bar.showsNoticeBadge: bar.showNotice()
            case "dismiss": bar.dismissNotice()
            case "settings": bar.openNoticeSettings()
            case "learnMore": bar.openNoticeLearnMore()
            default: return false
            }
        default: return false
        }
        return true
    }

    /// SidebarActions.openTyped: an address opens as a new tab, anything else is searched.
    func openTyped(_ typed: String) {
        let url = store.isAddress(typed, profile: typingProfile) ? SuggestionEngine.urlFromInput(typed) : commandBar.engine.searchURL(typed)
        opens(in: store.focusedSpaceID) { [store, window] in store.createTab(url: url, window: window, fresh: true) }
    }

    /// MainWindowController.handleCommit, for one window.
    private func commit(_ s: Suggestion?, typed: String, mode: CommandBarMode) {
        if little != nil { return commit(little: s, typed: typed) }
        let query = commandBar.query, before = shownNow
        // The open tab this pick chose, or the empty one its page filled.
        var picked: UUID?
        // A command that opens the bar again (Add Split View) leaves the Library to the pick made there.
        defer { if !commandBar.isOpen { closeLibrary(shownBefore: before, picked: picked) } }
        // `asked`: the password was given meanwhile.
        func open(_ url: String, address: Bool = false, asked: Bool = false) {
            // yor://archive: a place of the app's, not a page.
            if address, let place = DesktopAddress.place(typed: url) { return perform(place) }
            if !asked { store.recordQuerySelection(query: query, url: url) }
            if let peek = barPeek, peeks[peek] != nil { return loadPeek(url, in: peek) }
            let selected = store.selectedTab, fillsEmpty = selected?.isEmptyTab == true
            // A pinned tab keeps to its host: another host's address opens a Today tab (Arc).
            let leavesPinned = !fillsEmpty && store.selectedTabID.map(store.isPinned) == true
                && PinnedNavigation.typedURLOpensNewTab(url, from: selected?.tab?.url ?? "")
            let route = store.settings.space(forTypedURL: url).flatMap { store.space($0) == nil ? nil : $0 }
            let group = commandBar.group.flatMap { store.item($0)?.isFolder == true ? $0 : nil }
            let focused = store.focusedSpaceID
            let destination = TypedDestination.of(loadsInSelectedTab: (mode == .editURL || fillsEmpty) && selected != nil && !leavesPinned,
                                                  route: route, focused: focused, group: group)
            if address, !asked { store.recordTyped(url: url, profile: store.profileID(space: destination.space(focused: focused))) }
            // Its route may be a Little Window, which leaves this window's tab as it is (#2320).
            if mode == .newTab, destination != .selectedTab, !store.isStandalone(window: window), case .littleWindow(let space)? = store.settings.littleWindow(forTypedURL: url) {
                return shared.openLittle(url, space: space.flatMap { store.space($0) != nil && !store.isIncognito(space: $0) ? $0 : nil }, from: self)
            }
            if store.isLocked(space: destination.space(focused: focused)) {
                return opens(in: destination.space(focused: focused)) { [weak self] in
                    open(url, address: address, asked: true)
                    self?.closeLibrary(shownBefore: before, picked: picked)
                }
            }
            if mode == .newTab, destination != .selectedTab,
               let existing = store.reusableTab(for: url, in: destination.space(focused: focused), fresh: true) {
                store.selectTab(existing, in: destination.space(focused: focused))
                picked = existing
                return
            }
            switch destination {
            case .selectedTab:
                if fillsEmpty { picked = store.selectedTabID }
                if let id = store.selectedTabID { load(url, in: id) }
            case .routed(let space):
                store.focusSpace(space)
                store.createTab(url: url, in: space, fresh: true)
            case .newTab: store.createTab(url: url, fresh: true)
            case .group(let id):
                store.createTab(url: url, in: store.spaceID(ofItem: id), parent: id, index: store.item(id)?.children.count, fresh: true)
            }
        }
        let search = commandBar.engine.searchURL
        guard let s else {
            if typed.isEmpty { return }
            let address = store.isAddress(typed, profile: typingProfile)
            return open(address ? SuggestionEngine.urlFromInput(typed) : search(typed), address: address)
        }
        switch s.kind {
        case .switchToTab(let id):
            store.recordQuerySelection(query: query, url: s.url ?? "")
            picked = id
            showPicked(id)
        case .archived(let id):
            if store.selectedTab?.isEmptyTab == true, store.selectedTabID.flatMap(store.splitContaining) != nil {
                if store.restoreArchived(id, select: false) != nil { showPicked(id) }
            } else {
                // Air Traffic Control names the place, as for the Library's Restore and a typed address (#2320).
                let route = store.isStandalone(window: window) ? (space: nil, opened: false) : routeArchived(id)
                if !route.opened { opens(in: spaceRestoring(id, into: route.space)) { [store] in store.restoreArchived(id, into: route.space) } }
            }
        case .navigate:
            let address = TypedURL.navigation(typed: typed, rowURL: s.url, rowIsForTyped: typed == commandBar.query,
                                              typedHosts: store.typedHosts(profile: typingProfile))
            open(address ?? search(typed), address: address != nil)
        case .search: open(s.url ?? search(typed))
        case .history, .topDomain: open(s.url ?? "", address: true)
        case .command(let id): if !run(extensionCommand: id) { perform(id) }
        case .switchSpace(let id): store.focusSpace(id)
        case .moveToSpace(let id): moveOpenTab(toSpace: id) { [weak self] in self?.closeLibrary(shownBefore: before) }
        case .revealFolder(let id):
            // A folder of another space leaves the sidebar as it is, and the Library over it.
            guard store.spaceID(ofItem: id) == store.focusedSpaceID else { return }
            leaveLibrary()
            store.revealInSidebar(id)
            store.setExpanded(id, true)
            store.updateWindow(window) { $0.sidebarVisible = true }
        case .moveToFolder(let id): moveOpenTab(toFolder: id) { [weak self] in self?.closeLibrary(shownBefore: before) }
        }
    }

    /// Where an archived tab comes back, from the Library's Restore or its row in the bar (AppDelegate.routeArchived): in the space
    /// Air Traffic Control names for its page, or (nil) where it was closed. A rule for a Little Window opens the page in one here
    /// and takes the tab out of the Archive: `opened`, nothing is left to restore (#2320).
    func routeArchived(_ id: UUID) -> (space: UUID?, opened: Bool) {
        guard let url = store.archive.first(where: { $0.id == id })?.previewURL else { return (nil, false) }
        switch store.settings.destination(forRestoredURL: url) {
        case .space(let space)?: return (space, false)
        case .littleWindow(let space)?:
            shared.openLittle(url, space: space.flatMap { store.space($0) != nil && !store.isIncognito(space: $0) ? $0 : nil }, from: self)
            store.removeFromArchive(id)
            return (nil, true)
        case .mostRecentSpace?, nil: return (nil, false)
        }
    }

    /// Where store.restoreArchived puts it.
    func spaceRestoring(_ id: UUID, into routed: UUID?) -> UUID {
        [routed, store.archive.first { $0.id == id }?.sourceSpaceID].compactMap { $0 }.first { store.space($0) != nil } ?? store.focusedSpaceID
    }

    /// The profile of the space in use, whose history says which one-word hosts are addresses (MainWindowController.typingProfile).
    var typingProfile: UUID? { store.profileID(space: store.focusedSpaceID) }

    /// The page a row opens anew, nil for a row that opens none.
    private func pageURL(_ s: Suggestion?, typed: String) -> String? {
        let url: String?
        switch s?.kind {
        case .command, .switchSpace, .moveToSpace, .moveToFolder, .revealFolder: return nil
        case .search: url = s?.url ?? commandBar.engine.searchURL(typed)
        case .navigate, nil:
            if typed.isEmpty { return nil }
            url = store.isAddress(typed, profile: typingProfile) ? SuggestionEngine.urlFromInput(typed) : commandBar.engine.searchURL(typed)
        default: url = s?.url
        }
        return url?.isEmpty == false ? url : nil
    }

    /// MainWindowController.openInSplit: Alt+Return.
    private func openInSplit(_ s: Suggestion?, typed: String) -> Bool {
        if little != nil { return false }
        let before = shownNow
        defer { closeLibrary(shownBefore: before) }
        guard let current = store.selectedTabID, store.item(current)?.isEmptyTab == false else { return false }
        if case .switchToTab(let id)? = s?.kind {
            guard id != current, store.spaceID(ofItem: id) == store.spaceID(ofItem: current) else { return false }
            store.recordQuerySelection(query: commandBar.query, url: s?.url ?? "")
            return openInSplit(tab: id)
        }
        guard store.paneTabIDs(for: current).count < store.splitPaneLimit else {
            toast(L10n.tr("Cannot Add New Pane"))
            return true
        }
        guard let url = pageURL(s, typed: typed) else { return false }
        store.recordQuerySelection(query: commandBar.query, url: url)
        return store.addEmptyPane(nextTo: current, placement: .end, url: url) != nil
    }

    /// MainWindowController.openInBackground: ⌘Return's new tab behind the page, the bar still open.
    private func openInBackground(_ s: Suggestion?, typed: String) -> Bool {
        // Behind a lock it is Return, which asks.
        guard !store.isLocked(space: store.focusedSpaceID), let url = pageURL(s, typed: typed) else { return false }
        store.recordQuerySelection(query: commandBar.query, url: url)
        if let existing = store.reusableTab(for: url, in: store.focusedSpaceID, fresh: true) {
            let before = shownNow
            store.selectTab(existing)
            closeLibrary(shownBefore: before, picked: existing)
            // The bar's own pick, which it stays open over.
            underBar = nil
            return true
        }
        let tab = store.createTab(url: url, select: false, fresh: true)
        store.markUnread(tab.id, false)
        order("load", id: tab.id)
        return true
    }
}
