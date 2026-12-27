import CraCore
import Foundation

/// Settings as the interface draws them: the page in view, and on Shortcuts the commands with their keys.
struct SettingsState: Encodable {
    struct ShortcutRow: Encodable {
        var id: String
        var name: String
        /// What it does [ShortcutDescriptions].
        var detail: String
        /// As this keyboard writes them: "Ctrl+Shift+T".
        var keys: [String]
        var custom: Bool
        var priority: ShortcutPriority
        /// Whose its keys are too, in words.
        var conflict: String?
    }
    /// The pinned tabs and favorites that can have keys of their own (PinnedTabShortcut).
    struct PinShortcuts: Encodable {
        struct Row: Encodable {
            var id, name, detail: String
            var keys: [String]
            /// It is no longer pinned: its keys can only be removed.
            var gone: Bool
        }
        struct Group: Encodable { var title: String; var rows: [Row] }
        var groups: [Group]
        /// The tab in front, when it is one of them: chosen as the list opens.
        var current: String?
    }
    struct ShortcutNote: Encodable { var id: String; var text: String }
    struct Priority: Encodable { var id: ShortcutPriority; var title: String; var subtitle: String }

    var page: DesktopSettings.Page
    var tab: String
    var tabs: [DesktopSettings.Tab]
    var sections: [DesktopSettings.Section]
    var shortcuts: [ShortcutRow]?
    var priorities: [Priority]?
    var pinShortcuts: PinShortcuts?
    /// Why the keys recorded for `id` weren't taken.
    var shortcutNote: ShortcutNote?
    var engines: EnginesState?
    var profiles: ProfilesState?
    var blockLists: BlockListsState?
    var keepActive: DesktopKeepActive?
    var linkHandlers: LinkHandlersState?
    var apps: AppsState?
    var extensions: ExtensionsState?
    var plugins: PluginsState?
    var containers: DesktopContainers.Page?
    var watches: WatchesState?
    var translation: DesktopTranslation.Settings?
    var routes: RoutesState?
    var quickActions: QuickActionsState?
    var appIcon: AppIconState?
    var card: DesktopMemberCard?
    /// The banner over it: Cra isn't the default browser.
    var asksDefault: Bool?
    var agents: AgentSettingsState?
    /// What the search finds, once something is typed.
    var found: [DesktopSettings.Found]?
    /// The row a pick went to, lit for a moment: `n` is new each time.
    var lit: Lit?
    struct Lit: Encodable { var row: String; var n: Int }
}

extension Shell {
    var settingsState: SettingsState? {
        guard let page = settingsPage else { return nil }
        return SettingsState(page: page, tab: page.tab.rawValue, tabs: DesktopSettings.tabs(fullName: memberName, toolbar: store.settings.addressBarPlacement == .toolbar),
                             sections: sections(page, store.settings), shortcuts: page == .shortcuts ? shortcutRows : nil,
                             priorities: page == .shortcuts ? ShortcutPriority.allCases.map { .init(id: $0, title: $0.title, subtitle: $0.subtitle) } : nil,
                             pinShortcuts: page == .shortcuts ? pinShortcuts : nil, shortcutNote: page == .shortcuts ? shortcutNote : nil,
                             engines: page == .profiles ? enginesState : nil, profiles: page == .profiles ? profilesState : nil, blockLists: blockListsState, keepActive: keepActiveState, linkHandlers: linkHandlersState, apps: appsState, extensions: extensionsState, plugins: pluginsState, containers: containersPage, watches: watchesState, translation: translationSettings, routes: routesState, quickActions: quickActionsState,
                             appIcon: page == .appIcon && shared.appIconTurns >= 0 ? AppIcon.state : nil,
                             card: page == .sync ? memberCard : nil, asksDefault: page == .sync && !shared.isDefaultBrowser ? true : nil,
                             agents: agentSettings, found: settingsQuery.isEmpty ? nil : foundSettings, lit: settingsLit)
    }

    private func sections(_ page: DesktopSettings.Page, _ settings: AppSettings) -> [DesktopSettings.Section] {
        page == .agents ? DesktopAgents.sections(MCPServer.shared.shownSettings, on: MCPServer.shared.enabled) : page == .profiles ? profileSections : page == .reports ? DesktopPerformance.sections(settings, report: shared.performance.report) : page == .about && translationReset ? resetSections(sectionsOf(page, settings)) : sectionsOf(page, settings)
    }

    /// The button that reset the translations' choices says so.
    private func resetSections(_ sections: [DesktopSettings.Section]) -> [DesktopSettings.Section] {
        sections.map { section in
            var section = section
            section.buttons = section.buttons?.map { $0.value == "resetTranslation" ? .init(value: $0.value, title: L10n.tr("Done")) : $0 }
            return section
        }
    }

    private func sectionsOf(_ page: DesktopSettings.Page, _ settings: AppSettings) -> [DesktopSettings.Section] {
        withSecureDNS(DesktopSettings.sections(page, settings, listsInUse: page == .privacy ? BlockLists.shared.inUse : nil,
                                                                       toolbarKeys: bindings.action("toggleToolbar")?.primary.map { DesktopKeys.press(for: $0).display }, system: page == .general ? system : nil,
                                                                       browsers: page == .sync ? ImportSource.allCases.filter { !$0.kind.takesExportedFile && $0.isAvailable }.map(\.name) : [],
                                                                       sync: page == .sync ? syncState : nil, updates: page == .about ? shared.updates.settings : nil,
                                                                       shortcutEverywhere: page == .views ? DesktopGlobalKey.row(settings, chords: bindings.action(DesktopGlobalKey.action)?.shortcuts ?? [], answer: shared.globalKey) : nil,
                                                                       about: page == .about ? .init(cra: shared.diagnostics, folder: AppPaths.supportDir.path) : nil, windowsMove: shared.windowsFloat))
    }

    private var foundSettings: [DesktopSettings.Found] {
        DesktopSettings.search(settingsQuery, fullName: memberName, all: { self.sections($0, DesktopSettings.unfolded(self.store.settings)) }, shown: { self.sections($0, self.store.settings) })
    }

    private var system: DesktopSettings.System {
        .init(isDefaultBrowser: shared.isDefaultBrowser, opensAtLogin: shared.loginTurns >= 0 && LoginItem.isOn, engine: engineChoice, defaultProfile: store.profiles.isEmpty ? nil : store.profileName(nil),
              languages: DesktopTexts.choices, restarts: DesktopTexts.needsRestart(chosen: store.settings.language))
    }

    private var pinShortcuts: SettingsState.PinShortcuts {
        let assigned = Dictionary(uniqueKeysWithValues: bindings.tabActions.map { ($0.id, $0.shortcuts) })
        let all = PinnedTabShortcut.targets(in: store.orderedSpaces.filter { !store.isLocked(space: $0.id) }, assigned: assigned, tabs: store.tabs(under:))
        let groups = PinnedTabShortcut.Kind.allCases.compactMap { kind -> SettingsState.PinShortcuts.Group? in
            let rows = all.filter { $0.kind == kind }.map {
                SettingsState.PinShortcuts.Row(id: $0.id, name: $0.title, detail: $0.subtitle, keys: $0.shortcuts.map { DesktopKeys.press(for: $0).display }, gone: kind == .unavailable)
            }
            return rows.isEmpty ? nil : .init(title: kind.title, rows: rows)
        }
        let current = store.selectedTabID.map(PinnedTabShortcut.actionID)
        return .init(groups: groups, current: all.contains { $0.id == current } ? current : nil)
    }

    private var pinKeys: [(id: UUID, keys: [DesktopKeys.Press])] {
        bindings.tabActions.compactMap { a in PinnedTabShortcut.tabID(for: a.id).map { ($0, a.shortcuts.map { DesktopKeys.press(for: $0) }) } }
    }
    /// A tab that still has its keys, by name.
    private func pinTitle(_ id: UUID) -> String? {
        guard let item = store.item(id), store.isPinned(id), PinnedTabShortcut.accepts(item) else { return nil }
        return store.isLocked(item: id) ? store.spaceID(ofItem: id).flatMap(store.space)?.title : item.displayTitle
    }

    /// ShortcutRecorder.record for the command or the pinned tab `id`; a refusal is said in its place.
    private func record(_ press: DesktopKeys.Press?, for id: String) -> Bool {
        shortcutNote = nil
        guard let tab = PinnedTabShortcut.tabID(for: id) else {
            guard let press, let chord = DesktopKeys.chord(for: press) else { return false }
            if let note = DesktopPinShortcuts.refusal(press, tabs: pinKeys, title: pinTitle) { shortcutNote = .init(id: id, text: note) } else { bindings.setShortcuts([chord], for: id) }
            return true
        }
        guard let press else { return false }
        let commands = bindings.actions.filter { offers($0.id) }.map { (name: L10n.lookup($0.name), keys: $0.shortcuts.map { DesktopKeys.press(for: $0) }) }
        switch DesktopPinShortcuts.record(press, for: tab, commands: commands, tabs: pinKeys, title: pinTitle) {
        case .success(let chord): bindings.setShortcuts([chord], for: id)
        case .failure(let refused): shortcutNote = .init(id: id, text: refused.note)
        }
        return true
    }

    /// ShortcutsPane's list: every command this app has, by name.
    private var shortcutRows: [SettingsState.ShortcutRow] {
        let actions = bindings.actions.filter { $0.section != .help && offers($0.id) }
        let presses = actions.map { action in (action, action.shortcuts.map(DesktopKeys.press)) }
        // Whose its keys are too: the first of them another command has (ShortcutConflicts).
        let conflict = { (id: String, keys: [DesktopKeys.Press]) -> String? in
            for key in keys {
                guard let other = presses.first(where: { $0.0.id != id && $0.1.contains(key) }) else { continue }
                return L10n.tr("\(key.display) is already in use by “\(L10n.lookup(other.0.name))”")
            }
            return nil
        }
        return presses.map { action, keys in
            .init(id: action.id, name: L10n.lookup(action.name),
                  detail: LiveFolderPluginStore.shared.entry(forCommand: action.id)?.package.manifest.command?.description ?? DesktopShortcuts.description(of: action.id, name: action.name), keys: keys.map(\.display), custom: bindings.isOverridden(action.id),
                  priority: bindings.priority(of: action.id),
                  conflict: conflict(action.id, keys))
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// The engine asks where, over this window. `reveal`: and shows the file in its folder.
    func save(_ text: String, as name: String, reveal: Bool) {
        // A test's, in place of the dialog, as on the Mac.
        if ProcessInfo.processInfo.environment["CRA_TEST_EXPORT_DATA"] == "1" {
            try? text.write(to: AppPaths.file("data-export.\((name as NSString).pathExtension)"), atomically: true, encoding: .utf8)
            return
        }
        shared.order("saveFile", text: text, title: name, n: reveal ? 1 : 0, in: window)
    }

    func open(settings page: DesktopSettings.Page) {
        settingsPage = page
        filterEdit = nil
        shortcutNote = nil
        (showsBlockLists, showsLinkHandlers, showsRoutes, showsQuickActions) = (false, false, false, false)
        closeKeepActive()
        (showsApps, showsWatches, showsTranslation, translationReset) = (false, false, false, false)
        (engineProblem, engineWaiting) = (nil, nil)
        if page == .profiles { choose(profile: settingsProfile) }
        // They may have changed since.
        shared.tellEngine("secureDNS")
        (sharingExtension, extensionProblem) = (nil, nil)
        if page == .agents { MCPAgentInstaller.shared.refresh() }
        if page == .extensions { shared.listExtensions(loadedOnly: false) }
        if page == .general { shared.tellEngine("defaultBrowser") }
    }

    func run(settings command: ShellCommand) -> Bool {
        switch command.do {
        case .openSettings:
            guard let page = DesktopSettings.Page(rawValue: command.title ?? DesktopSettings.Page.general.rawValue) else { return false }
            open(settings: page)
        // `title`: what is typed; with `n`, that row of what it finds is picked.
        case .settingsSearch:
            guard settingsPage != nil else { return false }
            settingsQuery = command.title ?? ""
            guard let n = command.n else { break }
            let found = foundSettings
            settingsQuery = ""
            guard found.indices.contains(n) else { return false }
            open(settings: found[n].page)
            settingsLit = found[n].row.map { .init(row: $0, n: (settingsLit?.n ?? 0) + 1) }
        case .closeSettings:
            (settingsQuery, settingsLit) = ("", nil)
            closeKeepActive()
            (settingsPage, engineProblem, engineWaiting, syncNotice) = (nil, nil, nil, nil)
        case .setSetting where settingsPage == .profiles: return set(profile: command)
        case .setSetting where command.title == DesktopSecureDNS.row || command.title == DesktopSecureDNS.customRow: return pick(secureDNS: command.url ?? "", in: command.title ?? "")
        case .setSetting where command.title.map(DesktopAgents.has) == true: return set(agent: command.title ?? "", to: command.url ?? "")
        case .setSetting where command.title == "blockLists": showsBlockLists = true
        case .setSetting where command.title == "keepActiveSites": showsKeepActive = .active
        case .setSetting where command.title == "lightWebsites": showsKeepActive = .light
        case .setSetting where command.title == "routes": showsRoutes = true
        case .setSetting where command.title == "quickActions": showsQuickActions = true
        case .setSetting where command.title == "linkHandlers":
            showsLinkHandlers = true
            shared.tellEngine("linkHandlers")
        case .setSetting where command.title == "watchedPages": showsWatches = true
        case .setSetting where command.title == "translation": showsTranslation = true
        // Its button says Done for a moment (ResetTranslatedSitesButton).
        case .setSetting where command.title == "resetTranslation":
            shared.translator.resetChoices()
            shared.tellTranslateMenus()
            translationReset = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.translationReset = false
            }
        case .setSetting where command.title == "installedApps":
            showsApps = true
            shared.reloadApps()
        case .setSetting where command.title == "searchEngine": return pickEngine(command.url ?? "")
        case .setSetting where command.title == "defaultBrowser": shared.tellEngine("defaultBrowser", n: 1)
        case .setSetting where command.title == "language":
            let code = command.url.flatMap { $0.isEmpty ? nil : $0 }
            guard code == nil || DesktopTexts.choices.contains(where: { $0.code == code }) else { return false }
            store.settings.language = code
        case .setSetting where command.title == "restartCra": shared.updates.reopen(shared)
        case .setSetting where command.title == "openAtLogin":
            guard command.url == "on" || command.url == "off" else { return false }
            LoginItem.set(command.url == "on")
            // It is a file, which nothing watches.
            shared.loginTurns += 1
        case .setSetting where command.title == "moreSettings":
            settingsPage = nil
            open(page: "chrome://settings", inProfile: nil)
        case .setSetting where command.title == "extensionShortcuts":
            settingsPage = nil
            open(page: DesktopExtensions.shortcutsPage, inProfile: nil)
        case .setSetting where command.title == "craSite" || command.title == "credits":
            settingsPage = nil
            open(page: command.title == "credits" ? "chrome://credits" : DesktopLinks.cra, inProfile: nil)
        case .setSetting where command.title == "sponsors" || command.title == "kofi":
            settingsPage = nil
            open(page: command.title == "kofi" ? DesktopLinks.kofi : DesktopLinks.sponsors, inProfile: nil)
        case .setSetting where command.title == "updates":
            guard let mode = command.url.flatMap(DesktopUpdate.Mode.init) else { return false }
            shared.updates.set(mode)
        case .setSetting where command.title == "about":
            order("copy", text: shared.diagnostics.line)
            toast(L10n.tr("Cra version copied to clipboard"))
        case .setSetting where command.title.flatMap(DesktopPerformance.Pick.init) != nil: if let pick = command.title.flatMap(DesktopPerformance.Pick.init) { run(performance: pick) }
        case .setSetting where command.title == "checkForUpdates": perform("checkForUpdates")
        case .setSetting where command.title == "importData": perform("importData")
        case .setSetting where command.title == "exportSpaces": save(DesktopBrand.yor.exported(SidebarExport.bookmarksHTML(store)), as: L10n.named(SidebarExport.fileName()), reveal: true)
        case .setSetting where command.title == "exportData": save(ArcDataExport.markdown(store.document, hiding: store.lockedSpaces), as: L10n.named(ArcDataExport.fileName), reveal: false)
        case .setSetting where command.title == "clearData":
            settingsPage = nil
            store.createTab(url: BrowsingDataClear.pageURL)
        case .setSetting where command.title == DesktopSync.stop: shared.sync.disable()
        case .setSetting where command.title.flatMap(DesktopSync.Pick.init) != nil: if let what = command.title.flatMap(DesktopSync.Pick.init) { pick(what) }
        case .folderPicked: return picked(command)
        // The favorites come together, or go back to their spaces.
        case .setSetting where command.title == "sharedFavorites":
            guard command.url == "on" || command.url == "off" else { return false }
            store.setFavoritesShared(command.url == "on")
        case .setSetting:
            guard let id = command.title, let value = command.url, let changed = DesktopSettings.setting(id, to: value, in: store.settings) else { return false }
            store.settings = changed
        // `n`: the key's code, `x`: its modifiers, as cra_shell_key takes them; no key leaves the command without one.
        case .setShortcut:
            guard let id = command.title, offers(id) || PinnedTabShortcut.tabID(for: id).map({ pinTitle($0) != nil || bindings.action(id) != nil }) == true else { return false }
            guard let code = command.n else {
                shortcutNote = nil
                bindings.setShortcuts([], for: id)
                break
            }
            let held = Int(command.x ?? 0)
            return record(DesktopKeys.Press(code: code, ctrl: held & 1 != 0, alt: held & 2 != 0, shift: held & 4 != 0), for: id)
        case .setShortcutPriority:
            guard let id = command.title, let priority = command.url.flatMap(ShortcutPriority.init(rawValue:)) else { return false }
            bindings.setPriority(priority, for: id)
        case .resetShortcut:
            guard let id = command.title else { return false }
            shortcutNote = nil
            bindings.resetShortcuts(for: id)
        case .resetShortcuts: bindings.resetOverrides()
        default: return false
        }
        return true
    }
}
