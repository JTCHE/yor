import AppKit
import CraCore
import Foundation

/// The Mac's commands (KeyBindingRegistry) on Windows and Linux, as AppDelegate.perform runs them.
extension Shell {
    /// Commands the engine runs on the shown page or its window, by Cra's own ids (cra_view.cc's kEngineCommands).
    static let engineCommands: Set<String> = [
        "goForward", "reload", "hardReload", "stop", "print", "savePageAs", "zoomIn", "zoomOut",
        "resetZoom", "viewSource", "devTools", "jsConsole", "inspectElement", "taskManager", "cast",
        "closeWindow",
    ]
    private static let own: Set<String> = [
        "newGroupWithTab", "closeGroup",
        "newTab", "editURL", "newFolder", "closeTab", "reopenClosedTab", "copyURL", "copyURLMarkdown", "goBack", "toggleSidebar",
        "collapsePinned", "collapseAllFolders", "expandAllFolders", "clearArchive", "pinTab", "favoriteTab", "duplicateTab", "resetTab",
        "unloadTab", "clearToday", "nextTab", "previousTab", "nextSpace", "previousSpace", "newSpace", "renameTab", "releaseNotes",
        "languageSettings", "clearBrowsingData", "manageExtensions", HistoryPage.action, "viewDownloads", "openPasswords",
        "appearanceAutomatic", "appearanceLight", "appearanceDark", "toggleDarkWebsites", "toggleDarkWebsiteForSite", "recentTab", "recentTabBackward", "recentTabAllSpaces", "recentTabAllSpacesBackward", "newTabInGroup",
        ReplacePinCommand.id, NewDocumentApp.commandID, "settings", "openExtensions", "clearCache", "clearCookies", "clearSiteData", "toggleToolbar",
        "revealTab", "openLibrary", "showArchive", "viewMedia", "viewBoosts", "viewEasels", "newBoost", "newEasel", "manageSpaces", "newWindow", "newIncognitoWindow", "newBlankWindow",
        "promoteLittleWindow", "littleWindowOpenInMenu", "newLittleWindow", "closeLittleWindows", OpenTabInLittleWindow.action,
        "importData", "connectAgent", "toggleDeveloperMode", "readerMode", "installApp", "notifyMe", "pictureInPicture", "pauseAllMedia", "newProfile", "changeProfile", "checkForUpdates", "joinNextMeeting",
        "exportDiagnostics", "editAdBlockFilters", "revealData", "copyAppInfo",
    ]

    /// Whether this app has the command yet: one that would do nothing isn't listed and leaves its keys to the page.
    static func has(_ id: String) -> Bool {
        if id == "checkForUpdates" { return Shared.running?.updates.version != nil }
        return engineCommands.contains(id) || own.contains(id) || moreCommands.contains(id) || splitCommands.contains(id) || findCommands.contains(id) || captureCommands.contains(id) || LiveFolderPluginStore.shared.entry(forCommand: id) != nil
            || ["item", "space", "moveTabToSpace", "splitPane"].contains { id.hasPrefix($0) && Int(id.dropFirst($0.count)) != nil }
    }

    static func offers(_ id: String, store: SidebarStore) -> Bool { has(id) && TabGroupEdits.offers(action: id, cards: store.settings.folderCards) }
    func offers(_ id: String) -> Bool { Self.offers(id, store: store) && (id != "stayOnTop" || shared.windowsFloat) && (id != "setDefaultBrowser" || !shared.isDefaultBrowser) }

    /// The command's keys on this keyboard.
    /// What the sidebar's help shows keys for: a space of the dock, the Library, Close on the open tab, and the buttons at its top.
    var tipKeys: [String: String] {
        let ids = store.spaceOrder.indices.prefix(9).map { "space\($0 + 1)" } + ["openLibrary", "closeTab", "clearToday", "toggleSidebar", "goBack", "goForward", "reload"]
            + ["newSpace", "newFolder", "newEasel", "newBoost", "addSplitView", "newTab"]
            // The sidebar's and the address' menus.
            + ["copyURL", "renameTab", "cast", "notifyMe", "duplicateTab", "unloadTab", "muteTab", "newGroupWithTab", "newTabInGroup", "flipSplitOrientation", "manageSpaces", "capturePage", "captureFullPage", "toggleToolbar"]
            // A narrow sidebar's •••.
            + ["hardReload", "clearCookies"]
        return Dictionary(uniqueKeysWithValues: ids.compactMap { id in shortcut(id).map { (id, $0.display) } })
    }

    func shortcut(_ id: String) -> DesktopKeys.Press? { bindings.action(id)?.primary.map(DesktopKeys.press) }

    /// Where a key press comes from (cra_shell.h).
    enum KeyPhase: Int32 { case beforePage = 0, afterPage = 1, interface = 2, released = 3 }

    /// `inField`: a page's own text field has the keys.
    /// Runs the command a press is for, when it is Cra's at this point (AppDelegate.handleReservedKey).
    func key(_ press: DesktopKeys.Press, phase: KeyPhase, isRepeat: Bool, inField: Bool = false) -> Bool {
        keyWaits = false
        if quits(press) {
            if !isRepeat { quit() }
            return true
        }
        if undoes(press, phase: phase) { return true }
        let matching = bindings.actions.filter { a in
            offers(a.id) && (a.id != "promoteLittleWindow" || shownPeek != nil || little != nil) && (a.id != "littleWindowOpenInMenu" || little != nil) && ExitShortcut.isLookedUpByKey(a.id) && a.shortcuts.contains { DesktopKeys.press(for: $0) == press }
        }
        guard let action = SharedShortcut.pick(from: matching.map(\.id), context: sharedShortcut).flatMap({ id in matching.first { $0.id == id } }) else { return jumps(press, phase: phase) }
        if phase == .beforePage {
            // ExtensionCommands.extensionTakesBeforePage: a command that can run keeps its key from the extensions, though the
            // page has it first.
            keyWaits = !ExtensionCommands.extensionTakesBeforePage(craRowCanRun: true, craRowHidden: false)
            let priority = bindings.priority(of: action.id)
            if priority == .useBoth {
                let at = ProcessInfo.processInfo.systemUptime
                guard useBoth.beforePage(action.id, at: at, isRepeat: isRepeat) else {
                    if !isRepeat { offerAgain(action, press, pressedAt: at) }
                    return false
                }
            } else if !priority.takesBeforePage(action.id, pageFieldHasKeys: inField) { return false }
        } else if useBoth.pageLeft(action.id) { toastText = nil }
        pressed = true
        defer { pressed = false }
        perform(action.id, held: (press.ctrl ? 1 : 0) | (press.alt ? 2 : 0))
        return true
    }

    /// A pinned tab's own keys show it from any space, over the bar too (AppDelegate.perform, KeyBindingRegistry.action).
    private func jumps(_ press: DesktopKeys.Press, phase: KeyPhase) -> Bool {
        guard let action = bindings.tabActions.first(where: { $0.shortcuts.contains { DesktopKeys.press(for: $0) == press } }),
              let tab = PinnedTabShortcut.tabID(for: action.id), phase != .beforePage || bindings.priority(of: action.id).takesBeforePage(),
              little == nil, panel == nil, !isOnboarding, asking == nil, !store.isStandalone(window: window),
              let item = store.item(tab), PinnedTabShortcut.accepts(item), store.isPinned(tab), !store.isLocked(item: tab),
              let space = store.spaceID(ofItem: tab, window: window), store.space(space) != nil, !store.isStandalone(space: space) else { return false }
        endCapture()
        if commandBar.isOpen { commandBar.close() }
        store.selectTab(tab, window: window)
        return true
    }

    /// The page kept the first press of a Use Both shortcut: a toast says the next one is Cra's.
    private func offerAgain(_ action: KeyAction, _ press: DesktopKeys.Press, pressedAt: TimeInterval) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(UseBothPresses.offerAfter))
            guard let self, self.useBoth.pageKept(action.id, pressedAt: pressedAt, now: ProcessInfo.processInfo.systemUptime,
                                                 offerTime: Self.toastTime) else { return }
            self.toast("\(press.display) \(UseBothPresses.againText(L10n.lookup(action.name)))", keys: press.display)
        }
    }

    /// `held`: the press's Ctrl and Alt, as cra_shell_key has them.
    func perform(_ id: String, held: Int = 0) {
        if let panel { return perform(panel: panel, id, held: held) }
        guard offers(id), !isOnboarding && asking == nil || id == "closeWindow" else { return }
        store.recordCommandUse(id)
        if popupShown, id == "closeTab" || id == "closeWindow" { return order("closePopup") }
        // Any other command ends the mode before it runs.
        if id != "capturePage" { endCapture() }
        if id != "capturePortrait" { endPortrait() }
        if Self.captureCommands.contains(id) {
            commandBar.close()
            return perform(capture: id)
        }
        // MainWindowController.takeOverFromAgent: an agent at work is stopped before the page is.
        if id == "stop", little == nil ? agents.pills.takeOver() : littlePage.flatMap({ shared.handoffs[$0.id] })?.takeOverHandoff() == true { return }
        if perform(easel: id) { return }
        if little != nil, Self.findCommands.contains(id) { return perform(find: id) }
        if little != nil, perform(little: id) { return }
        if waitsForUnlock(id, held: held) { return }
        let barOpen = commandBar.isOpen, tabBefore = store.selectedTabID, spaceBefore = store.focusedSpaceID, openings = commandBar.openings
        defer {
            if store.focusedSpaceID != spaceBefore { commandBar.follow(space: store.focusedSpaceID) }
            if CommandBarShortcut.closesBar(openBefore: barOpen, openAfter: commandBar.isOpen, tabBefore: tabBefore, tabAfter: store.selectedTabID,
                                            spaceChanged: store.focusedSpaceID != spaceBefore, openedBar: commandBar.openings != openings) {
                commandBar.close()
            }
        }
        if Self.findCommands.contains(id) { return perform(find: id) }
        if let peek = shownPeek, perform(peek: id, on: peek, held: held) { return }
        if Self.engineCommands.contains(id) { return order(id == "reload" && refreshesWithoutCache(tabBefore) ? "hardReload" : id, id: tabBefore) }
        if addLiveFolder(command: id) { return }
        let current = tabBefore, space = store.focusedSpaceID
        switch id {
        case "newTab":
            if CommandBarShortcut.newTabClosesBar(openMode: commandBar.isOpen ? commandBar.mode : nil, overPage: !home.searches) { commandBar.close() } else { openBar(.newTab) }
        case "editURL": openBar(.editURL)
        case "readerMode": toggleReader()
        case "toggleDeveloperMode": if !shownURL.isEmpty { store.settings.toggleDeveloperMode(url: shownURL) }
        case "installApp": installApp()
        case "notifyMe": showNotifyMe(for: nil)
        case "pictureInPicture": if let current { shared.togglePicture(current) }
        case "joinNextMeeting": joinNextMeeting()
        case "pauseAllMedia": shared.pauseAllMedia(from: self)
        case "newTabInGroup": if let group = current.flatMap({ store.groupForNewTab(of: $0) }) { openBar(.newTab, group: group) }
        case "newGroupWithTab": newGroupWithTab()
        case "closeGroup": if let group = current.flatMap({ store.groupToClose(with: $0) }) { closeGroupAsking(group, closing: true) }
        case "newSpace": beginSpaceCreation()
        case "newFolder": newFolder(in: space)
        case "closeTab":
            switch FileMenu.closeTab(commandBarOpen: commandBar.isOpen, tabSelected: current != nil, barInPage: home.searches, spaceLocked: store.isLocked(space: space)) {
            case .commandBar: commandBar.close()
            case .tab: if !closePicked(), let current { close(current, commandW: true) }
            case .window: order("closeWindow")
            case .nothing: break
            }
        case "reopenClosedTab": _ = reopenClosed()
        case "copyURL":
            if let url = barCopies {
                order("copy", text: url)
                commandBar.close()
                toastCopied(url, title: "")
                break
            }
            let ids = CleanURL.tabsToCopy(picked: picks, listed: store.listedTabIDs(in: space, window: window), open: current), picked = ids.compactMap { store.item($0)?.tab?.url }
            if picked.count > 1 {
                copyLinks(picked)
                break
            }
            guard let url = picked.first.map(CleanURL.withoutTrackers) else { break }
            order("copy", text: url)
            toastCopied(url, title: ids.first.flatMap(store.item)?.displayTitle ?? "")
        case "copyURLMarkdown":
            guard let item = current.flatMap(store.item), let url = item.tab?.url else { break }
            order("copy", text: CleanURL.markdown(title: item.displayTitle, url: url))
            toast(L10n.tr("Copied URL as Markdown"))
        case "goBack": goBack(current)
        case "toggleSidebar":
            // From the Library over a hidden sidebar, the tab list stays (pinSidebarFromLibrary).
            leaveLibrary()
            store.chooseSidebar(visible: !sidebarVisible, window: window)
        case "revealTab": revealTab()
        case "newWindow": shared.newWindow(from: self)
        case "newIncognitoWindow": shared.newWindow(incognito: true, from: self)
        case "newLittleWindow": shared.openLittle(nil, from: self)
        case "newProfile", "changeProfile": if !store.isStandalone(window: window) { profileDialog = .init(change: id == "changeProfile", space: space) }
        case "closeLittleWindows": for shell in shared.littles { shell.closeLittle() }
        case OpenTabInLittleWindow.action:
            if let item = current.flatMap(store.item), OpenTabInLittleWindow.opens(tabHasPage: item.isTab && !item.isEmptyTab, littleWindowInFront: false), let url = item.tab?.url {
                shared.openLittle(url, space: space, from: self)
            }
        case "newBlankWindow": shared.newWindow(blank: true, from: self)
        case "collapsePinned": store.togglePinnedCollapsed(space)
        case "collapseAllFolders": store.setAllFoldersExpanded(false, inSpace: space)
        case "expandAllFolders": store.setAllFoldersExpanded(true, inSpace: space)
        case "clearArchive": ask(.clearArchive) { [weak self] n, _ in if n == 0 { self?.store.clearArchive() } }
        case "pinTab":
            guard let current else { break }
            let was = store.isPinned(current)
            let group = group(for: current)
            if group.count > 1 { store.togglePinned(group, following: current) } else { store.togglePinned(current) }
            if store.isPinned(current) != was {
                toast(PinTabToast.text(pinned: !was, spaceTitle: store.spaceID(ofItem: current).flatMap(store.space)?.title ?? ""))
            }
        case "favoriteTab": if let current { store.isFavorite(current) ? store.removeFromFavorites(current) : store.addToFavorites(current) }
        case "renameTab": if let current { rename(tab: current) }
        case "duplicateTab": if let current { store.duplicateTab(current) }
        case "resetTab": if let current { reset(current) }
        case ReplacePinCommand.id: if let current { store.setPinnedHomeToCurrent(current) }
        case NewDocumentApp.commandID:
            if let doc = store.settings.newDocumentApp(profileID: store.profileID(space: space)) { store.createTab(url: doc.url) }
        case "unloadTab":
            guard let current else { break }
            unload(current)
        case "clearToday": store.clearToday(space, playing: audible)
        case "settings": if settingsPage == nil { open(settings: .general) } else if showsSheets { settingsPage = nil } else { shared.showPanel(.settings) }
        case "connectAgent": open(settings: .agents)
        case "editAdBlockFilters": editFilters()
        case "importData": if importFlow == nil { (settingsPage, importFlow) = (nil, ImportFlow(shared)) }
        case "checkForUpdates":
            settingsPage = nil
            shared.updates.check(in: window)
        case "openExtensions": openExtensions(held: held & 1 != 0)
        case "toggleToolbar": store.settings.showToolbar.toggle()
        case "clearCache": clear(.cache)
        case "clearCookies": clear(.cookies)
        case "clearSiteData": clear(.siteData)
        case "nextTab": step(1)
        case "previousTab": step(-1)
        case "recentTab", "recentTabBackward", "recentTabAllSpaces", "recentTabAllSpacesBackward": cycleTabs(id, held: held)
        case "nextSpace": stepSpace(1)
        case "previousSpace": stepSpace(-1)
        case "revealData": order("showFile", text: AppPaths.supportDir.path)
        case "copyAppInfo":
            order("copy", text: shared.diagnostics.info)
            toast(L10n.tr("Copied Cra Info!"))
        case "exportDiagnostics": exportDiagnostics()
        case "releaseNotes": store.createTab(url: shared.updates.notes)
        case "languageSettings": store.createTab(url: BrowserLanguages.settingsPage)
        case "clearBrowsingData": store.createTab(url: BrowsingDataClear.pageURL)
        case "manageExtensions": store.createTab(url: "chrome://extensions")
        case HistoryPage.action: viewHistory()
        case "openLibrary": openLibrary(nil, toggle: true)
        case "viewDownloads": openLibrary(.downloads, toggle: true)
        case "showArchive": openLibrary(.archive, toggle: false)
        case "viewMedia": openLibrary(.media, toggle: false)
        case "viewBoosts": openLibrary(.boosts, toggle: false)
        case "viewEasels": openLibrary(.easels, toggle: false)
        case "newBoost": openBoost()
        case "newEasel": newEasel()
        case "manageSpaces": if !store.isStandalone(window: window) { openLibrary(.spaces, toggle: false) }
        case "openPasswords": store.createTab(url: "chrome://password-manager/passwords")
        case "appearanceAutomatic": store.settings.websiteAppearance = .automatic
        case "appearanceLight": store.settings.websiteAppearance = .light
        case "appearanceDark": store.settings.websiteAppearance = .dark
        case "toggleDarkWebsites": store.settings.darkenWebsites.toggle()
        case "toggleDarkWebsiteForSite": toggleDarkSite()
        default:
            if perform(split: id, current: current) || perform(more: id, current: current) { break }
            if id.hasPrefix("item"), let n = Int(id.dropFirst(4)) {
                let tabs = store.numberedTabs(in: space)
                // The last one for 9 (Arc's "Go to last Sidebar Item").
                if n == 9, let last = tabs.last { store.selectTab(last) } else if n - 1 < tabs.count { store.selectTab(tabs[n - 1]) }
            } else if id.hasPrefix("space"), let n = Int(id.dropFirst(5)) {
                if n - 1 < store.spaceOrder.count { store.focusSpace(store.spaceOrder[n - 1]) }
            } else if id.hasPrefix("moveTabToSpace"), let n = Int(id.dropFirst(14)), n - 1 < store.spaceOrder.count {
                moveOpenTab(toSpace: store.spaceOrder[n - 1])
            }
        }
    }

    /// MainWindowController.closeTab: a Today tab is archived; a pinned one keeps its row and unloads; a favorite is
    /// only deselected. The pages that go with it are asked first.
    func close(_ id: UUID, commandW: Bool = false, fromItsMenu: Bool = false) {
        guard store.item(id)?.isTab == true else { return }
        let pinned = store.isPinned(id)
        leave(.tab(id, commandW: commandW, fromItsMenu: fromItsMenu), asking: TabCloseQuestion.pages(tab: id, pinned: pinned, unloads: pinned && pinnedClose(id, fromItsMenu: fromItsMenu) == .unloadToPinnedPage,
                                                                          panes: store.paneTabIDs(for: id), loaded: hasPage))
    }

    private func isAway(_ id: UUID) -> Bool { store.item(id)?.tab.map { !$0.savedURL.isEmpty && $0.url != $0.savedURL } ?? false }

    private func pinnedClose(_ id: UUID, fromItsMenu: Bool) -> CloseSuccessor.PinnedClose {
        CloseSuccessor.pinnedClose(isFavorite: store.isFavorite(id), fromItsMenu: fromItsMenu, audible: audible.contains(id), awayFromPinnedPage: isAway(id))
    }

    func closeNow(_ id: UUID, commandW: Bool = false, fromItsMenu: Bool = false) {
        guard store.item(id)?.isTab == true else { return }
        guard store.isPinned(id) else {
            if commandW { store.archiveTabClosedWithCommandW(id) } else { store.archiveTab(id, reason: .manual) }
            return
        }
        let window = store.activeWindowID, wasSelected = store.selectedTabID == id
        let away = isAway(id)
        switch pinnedClose(id, fromItsMenu: fromItsMenu) {
        case .deselectKeepingPage, .deselectGoingHome:
            store.favoritesClosedWithCmdW.insert(id)
            if wasSelected { store.selectTab(store.closeSuccessor(ofDeselectedFavorite: id, window: window)) }
            if away { reset(id) }
        case .unloadToPinnedPage:
            for page in store.closePinnedTab(id, wasOpen: wasSelected) { unloadPage(page) }
            if wasSelected { store.selectTab(store.closeSuccessor(ofPinned: id, window: window)) }
        }
    }

    /// Every pane of a split goes to sleep with it.
    func unload(_ id: UUID) {
        let panes = store.paneTabIDs(for: id)
        if let shown = store.selectedTabID, panes.contains(shown) { store.selectTab(store.unloadSuccessor(of: id, window: store.activeWindowID)) }
        for pane in panes { unloadPage(pane) }
    }

    /// Its Peek goes with it.
    private func unloadPage(_ id: UUID) {
        peeks.drop(from: id)
        order("unload", id: id)
    }

    func reset(_ id: UUID) {
        if let home = store.resetPinnedTab(id) { order("navigate", id: id, text: home) }
    }

    func load(_ url: String, in id: UUID) {
        store.updateTab(id, url: url)
        order("navigate", id: id, text: url)
    }

    private func step(_ delta: Int) {
        let tabs = store.shortcutTabs(in: store.focusedSpaceID)
        guard !tabs.isEmpty else { return }
        let index = store.selectedTabID.flatMap(tabs.firstIndex(of:)) ?? (delta > 0 ? -1 : 0)
        store.selectTab(tabs[(index + delta + tabs.count) % tabs.count])
    }

    private func stepSpace(_ delta: Int) {
        guard let index = store.spaceOrder.firstIndex(of: store.focusedSpaceID), store.spaceOrder.indices.contains(index + delta) else { return }
        store.focusSpace(store.spaceOrder[index + delta])
    }
}
