import CraCore
import Foundation

/// What the interface needs for a space's menu (SpaceMenu on the Mac): its rows wherever it opens, and its Search Engine ▸.
struct SpaceMenuState: Encodable {
    struct Engine: Encodable { var keyword: String; var name: String }
    /// A space's row in a menu: its name and its icon.
    struct Target: Encodable {
        var id: UUID
        var title: String
        var emoji: String
        var symbol: String?
        var image: String?
        var tinted: Bool?
    }
    /// A folder a tab can go to.
    struct Place: Encodable { var id: UUID; var title: String; var depth: Int }
    /// The list's empty part has the header's.
    var header: [[String]]
    var dock: [[String]]
    var library: [[String]]
    /// "Default (Google)".
    var usual: String
    /// The space's own; nil: the usual one.
    var engine: String?
    var engines: [Engine]
}

extension Shell {
    func menu(of space: Space) -> SpaceMenuState {
        let rows = { (place: DesktopSpaceMenu.Place) in
            DesktopSpaceMenu.sections(spaceCount: self.store.orderedSpaces.count, incognito: self.store.isIncognito(space: space.id),
                                      headerHidden: self.store.hidesSpaceHeader(space.id), lock: self.store.lockState(space: space.id), containers: self.offersDefaultContainer(space), at: place)
        }
        // SpaceMenu.addSearchEngines.
        let path = store.profilePath(space: space.id), engines = SearchEngines.shared
        let own = space.searchEngine?.lowercased()
        let choices = ChromiumSearchEngine.spaceChoices(among: engines.keywords(profilePath: path, custom: store.settings.customSearchEngines))
        return SpaceMenuState(header: rows(.header), dock: rows(.dock), library: rows(.library),
                              usual: L10n.tr("Default (\(engines.defaultEngine(profilePath: path, legacy: store.settings.searchEngine).name))"),
                              engine: own.flatMap { own in choices.first { $0.keyword.lowercased() == own }?.keyword ?? own },
                              engines: choices.map { .init(keyword: $0.keyword, name: $0.name) })
    }

    /// A Blank Window's "Move to…" (SpaceHeaderView.moveToMenu).
    var moveTargets: [SpaceMenuState.Target]? {
        guard store.isBlank(window: window) else { return nil }
        return store.orderedSpaces.map {
            .init(id: $0.id, title: $0.title, emoji: $0.emoji, symbol: $0.symbol, image: Self.picture($0.iconImage), tinted: $0.tintsIconImage ? true : nil)
        }
    }

    /// Set Profile, Change Space Icon… and an engine have commands of their own.
    func act(_ press: DesktopSpaceMenu.Press, on space: Space, to target: UUID?) -> Bool {
        let id = space.id
        // Only what its menu has.
        guard DesktopSpaceMenu.sections(spaceCount: store.orderedSpaces.count, incognito: store.isIncognito(space: id),
                                        headerHidden: store.hidesSpaceHeader(id), lock: store.lockState(space: id), containers: offersDefaultContainer(space), at: press.place).joined().contains("\(press.item)") else { return false }
        if press.opensSpaceFirst(spaceIsOpen: store.focusedSpaceID == id) { store.focusSpace(id) }
        switch press.item {
        case .rename: if press.place.renamesInPlace { renaming = id } else { rename(space: space) }
        case .editTheme: openTheme(of: space)
        case .newFolder: renaming = store.settings.folderCards ? store.newGroup(inSpace: id) : store.newFolder(inSpace: id)?.id
        case .export:
            guard let target, target != id, store.space(target) != nil, !store.isStandalone(space: target) else { return false }
            store.exportSpace(id, intoFolderIn: target)
        case .manageSpaces: perform("manageSpaces")
        case .hideSpaceHeader: store.settings.showSpaceHeaderOnSingleSpace = false
        case .showSpaceHeader: store.showSpaceHeader()
        case .delete:
            guard store.orderedSpaces.count > 1 else { return false }
            delete(space: space)
        case .defaultContainer: return setDefaultContainer(target, of: space)
        case .lockNow: store.lock(space: id)
        case .unlock: shared.unlock(space: id, over: self)
        case .removeLock: shared.removeLock(ofSpace: id, over: self)
        case .changeIcon, .setProfile, .searchEngine, .liveFolders, .lock: return false
        }
        return true
    }

    /// `keyword`: one of its menu's; nil: the usual engine.
    func setEngine(_ keyword: String?, ofSpace id: UUID) -> Bool {
        guard let space = store.space(id), keyword == nil || menu(of: space).engines.contains(where: { $0.keyword == keyword }) else { return false }
        store.setSearchEngine(keyword, forSpace: id)
        return true
    }

    func rename(space: Space) {
        ask(.renameSpace(space.title)) { [weak self] n, input in
            guard n == 0, var now = self?.store.space(space.id), let name = SpaceRenameDialog.newName(input, current: now.title) else { return }
            now.rename(to: name)
            self?.store.updateSpace(now)
        }
    }

    func moveBlankWindow(asking id: UUID) -> Bool {
        let tabs = store.space(store.focusedSpaceID).map { store.children(of: $0.todayContainerID).map(\.id) } ?? []
        return moving(tabs, toSpace: id) { [weak self] in self?.moveBlankWindow(toSpace: id) ?? false }
    }

    /// AppDelegate.moveBlankWindow: its tabs go to the top of the space's Today, the one it had open opens in a normal
    /// window with its page as it was, and this one closes.
    func moveBlankWindow(toSpace id: UUID) -> Bool {
        guard store.isBlank(window: window), store.space(id) != nil, !store.isStandalone(space: id) else { return false }
        commandBar.close()
        let open = store.moveBlankWindowTabs(window, toSpace: id), target = shared.browserWindow(for: id)
        if let open, let url = store.item(open)?.tab?.url {
            store.selectTab(open, window: target)
            littleLeaving.append(PeekPage(id: open, url: url, profile: profileFolder(of: open)))
            // Not before the other window has it.
            order("closeWindowOnceGiven")
        } else {
            store.focusSpace(id, window: target)
            order("closeWindow")
        }
        store.activeWindowID = target
        shared.bring(target, from: self)
        return true
    }
}
