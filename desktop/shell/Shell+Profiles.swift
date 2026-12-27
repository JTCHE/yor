import CraCore
import Foundation

/// One Chromium profile per Cra profile, as on the Mac: the shell names each page's folder, the engine loads it there.
extension Shell {
    /// The folder `tab`'s page loads in, its container's, its favorites list's or its space's; nil: Default's.
    func profileFolder(of tab: UUID) -> String? {
        store.profilePath(item: tab).map { URL(fileURLWithPath: $0).lastPathComponent }
    }

    /// The profiles a space can take, Default first.
    var profileRows: [ShellState.Profile] {
        [.init(id: nil, name: store.profileName(nil))] + store.profiles.map { .init(id: $0.id, name: $0.name) }
    }

    /// NewProfileDialog, or ChangeProfileDialog for a space; none once that space is gone.
    var profileDialogState: ProfileDialogState? {
        guard let asked = profileDialog, asked.space.map({ store.space($0) != nil }) ?? true else { return nil }
        // What is before the bold words, they, and what is after.
        let note = ProfileSyncNote.text(syncOn: shared.sync.location != nil), around = note.sentence.components(separatedBy: L10nSlots.at(0))
        return .init(change: asked.change, space: asked.space, note: [around[0], note.bold, around.dropFirst().joined()])
    }

    func run(profiles command: ShellCommand) -> Bool {
        switch command.do {
        case .profileSettings:
            let folder = command.profile ?? "Default"
            shared.icons.loaded(profile: folder)
            shared.kept[folder] = .init(languages: command.languages.map(BrowserLanguages.codes) ?? [], checksSpelling: command.on != false)
            if folder == "Default" || store.profiles.contains(where: { $0.directoryName == folder }) || store.containerFolders.contains(folder) {
                shared.settle(profile: folder)
                shared.shareExtensions(with: folder)
            }
            return true
        case .profile: return run(profile: command)
        default: break
        }
        guard !store.isStandalone(window: window) else { return false }
        switch command.do {
        case .profileDialog:
            if command.on == false { profileDialog = nil; return true }
            guard command.id.map({ store.space($0) != nil }) ?? true else { return false }
            profileDialog = .init(change: false, space: command.id)
        case .setProfile:
            // `title`: the profile's id; none: Default.
            let profile = command.title.flatMap(UUID.init(uuidString:))
            guard let id = command.id, store.space(id) != nil, !store.isIncognito(space: id),
                  command.title == nil || profile.map({ store.profile($0) != nil }) == true else { return false }
            profileDialog = nil
            store.setProfile(profile, forSpace: id)
        case .newProfile:
            guard let name = command.title?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return false }
            let made = store.createProfile(name: name), ticked = Set(command.ids ?? [])
            for space in store.orderedSpaces where ticked.contains(space.id) && !store.isIncognito(space: space.id) { store.setProfile(made.id, forSpace: space.id) }
            profileDialog = nil
        default: return false
        }
        return true
    }
}

/// Settings ▸ Profiles (ProfilesPane): the list, and on the right the chosen one's cards.
struct ProfilesState: Encodable {
    struct Entry: Encodable { var id: UUID?; var name, count: String }
    var intro = DesktopProfiles.intro
    var list: [Entry]
    var chosen: UUID?
    /// Default can't go, nor one a space uses.
    var canDelete: Bool
    var pages = DesktopProfiles.dataPages
}

/// What Chromium keeps for a loaded profile.
struct ProfileKept { var languages: [String]; var checksSpelling: Bool }

extension Shell {
    var profilesState: ProfilesState {
        .init(list: profileRows.map { .init(id: $0.id, name: $0.name, count: DesktopProfiles.count(store.spaces(usingProfile: $0.id).count)) },
              chosen: chosenProfile, canDelete: chosenProfile != nil && store.spaces(usingProfile: chosenProfile).isEmpty)
    }

    /// None once it is gone.
    private var chosenProfile: UUID? { store.profile(settingsProfile)?.id }
    private var chosenFolder: String { SearchEngines.folder(store.profilePath(profile: chosenProfile)) }

    var profileSections: [DesktopSettings.Section] {
        let kept = shared.kept[chosenFolder]
        return DesktopProfiles.sections(store.settings, .init(id: chosenProfile, engines: engineChoice, key: kagiKey, elsewhere: spacesElsewhere, languages: kept?.languages ?? [], checksSpelling: kept?.checksSpelling ?? true,
                                                              hasSpace: !store.spaces(usingProfile: chosenProfile).isEmpty,
                                                              folder: store.settings.downloadLocation(profileID: chosenProfile).folder(or: DownloadsFolder.current)))
    }

    /// Its cards need what its Chromium profile holds, so it loads.
    func choose(profile: UUID?) {
        settingsProfile = store.profile(profile)?.id
        (engineProblem, engineWaiting) = (nil, nil)
        SearchEngines.shared.warmKeywords(profilePath: store.profilePath(profile: settingsProfile))
    }

    private func run(profile command: ShellCommand) -> Bool {
        guard command.id == nil || store.profile(command.id) != nil else { return false }
        let id = command.id, name = store.profileName(id)
        switch command.title {
        case "choose": choose(profile: id)
        case "rename":
            ask(.renameProfile(name)) { [weak self] n, input in
                if n == 0 { self?.store.renameProfile(id, to: input) }
            }
        case "delete":
            guard let id, store.spaces(usingProfile: id).isEmpty else { return false }
            ask(.deleteProfile(name)) { [weak self] n, _ in
                guard n == 0, let self else { return }
                self.store.deleteProfile(id)
                self.choose(profile: nil)
            }
        case "page":
            guard let url = command.url.flatMap(DesktopProfiles.page) else { return false }
            settingsPage = nil
            open(page: url, inProfile: id)
        default: return false
        }
        return true
    }

    /// A row of its cards.
    func set(profile command: ShellCommand) -> Bool {
        guard let id = command.title, let value = command.url else { return false }
        let profile = chosenProfile, folder = chosenFolder
        switch id {
        case "searchEngine": return pickEngine(value)
        case "kagiLink": return askForKagiLink()
        case "searchSettings", "languages":
            guard let url = DesktopProfiles.page(id), id != "languages" || !store.spaces(usingProfile: profile).isEmpty else { return false }
            settingsPage = nil
            open(page: url, inProfile: profile)
        case "spellCheck":
            guard value == "on" || value == "off", !store.spaces(usingProfile: profile).isEmpty else { return false }
            // Shown at once; the engine says the same as it takes it.
            shared.kept[folder, default: .init(languages: [], checksSpelling: true)].checksSpelling = value == "on"
            shared.order("setSpellCheck", text: value, title: folder, in: window)
        case "downloadLocation" where value == "other":
            shared.order("pickFolder", text: L10n.tr("Choose where \(store.profileName(profile)) saves downloaded files."), title: "downloads \(DownloadLocation.key(profileID: profile))", in: window)
        case _ where DesktopProfiles.resetsEngine(id) != nil:
            guard let space = DesktopProfiles.resetsEngine(id), store.space(space) != nil else { return false }
            store.setSearchEngine(nil, forSpace: space)
        default:
            guard let changed = DesktopProfiles.setting(id, to: value, in: store.settings, profile: profile, others: store.profiles.map(\.id)) else { return false }
            store.settings = changed
            if id == "downloadLocation" { shared.settle(profile: folder) }
        }
        return true
    }

    /// From the engine: the folder picked for the profile filed under `key`.
    func picked(downloads path: String?, for key: String) -> Bool {
        let profile = UUID(uuidString: key)
        guard let path, HostPath.isAbsolute(path), key == DownloadLocation.key(profileID: nil) || store.profile(profile) != nil else { return false }
        store.settings = DesktopProfiles.saving(in: URL(fileURLWithPath: path, isDirectory: true), downloads: DownloadsFolder.current, store.settings, profile: profile)
        shared.settle(profile: SearchEngines.folder(store.profilePath(profile: profile)))
        return true
    }

    /// AppDelegate's View History: an incognito window has none, so it goes to the browser window's, the tab last used if there is one (#2320).
    func viewHistory() {
        guard incognito else { store.createTab(url: HistoryPage.url); return }
        guard let normal = shared.browsers[store.lastNormalWindowID] ?? shared.browsers.values.first(where: { !store.isStandalone(window: $0.window) }) else {
            return shared.newWindow(from: self, url: HistoryPage.url)
        }
        shared.order("activateWindow", in: normal.window)
        normal.within {
            let space = store.focusedSpaceID(window: normal.window)
            let open = store.visibleTabs(in: space).compactMap { t in t.tab.map { (id: t.id, url: $0.url, lastActive: $0.timeLastActiveAt ?? t.createdAt) } }
            if let tab = HistoryPage.reused(fromIncognito: true, tabs: open) { store.selectTab(tab, in: space) } else { store.createTab(url: HistoryPage.url) }
        }
    }

    /// AppDelegate.openProfilePage: one of Chromium's pages, in a space on that profile, one tab for each.
    func open(page url: String, inProfile profile: UUID?) {
        if store.isStandalone(window: window) {
            guard let normal = shared.browsers.values.first(where: { !store.isStandalone(window: $0.window) }) else { return shared.newWindow(from: self, url: url) }
            shared.order("activateWindow", in: normal.window)
            return normal.within { normal.open(page: url, inProfile: profile) }
        }
        let bare = { (url: String) in url.split(separator: "#", maxSplits: 1).first.map(String.init) ?? url }
        let place = { (id: UUID) in ExtensionPagePlacement.Space(id: id, profile: self.store.profileDirectoryName(space: id)) }
        let open = store.allTabs().compactMap { item -> (tab: UUID, space: UUID)? in
            guard item.tab.map({ bare($0.url) == bare(url) }) == true, let space = store.spaceID(ofItem: item.id) else { return nil }
            return (item.id, space)
        }
        let target = ExtensionPagePlacement.target(
            focused: place(store.focusedSpaceID(window: window)), spaces: store.orderedSpaces.filter { !store.isIncognito(space: $0.id) }.map { place($0.id) },
            profile: store.profile(profile)?.directoryName ?? "Default", openTabs: open,
            containerTabs: Set(open.map(\.tab).filter { store.container(ofItem: $0) != nil }), singleton: true)
        switch target {
        case .select(let tab): store.selectTab(tab, window: window)
        case .create(let space): store.createTab(url: url, in: space, select: true, window: window)
        }
    }
}

extension Shared {
    /// Gives a loaded profile what Cra keeps for it: its name (ChromiumProfileNames), and where its downloads go (DownloadDestinations).
    func settle(profile folder: String) {
        guard kept[folder] != nil, let window = current?.window else { return }
        let id = store.profiles.first { $0.directoryName == folder }?.id, location = store.settings.downloadLocation(profileID: id)
        order("setProfileName", text: store.profileName(id), title: folder, in: window)
        order("setDownloads", text: location.folder == nil ? "" : location.folder(or: DownloadsFolder.current).path, title: folder, n: location.askWhereToSave ? 1 : 0, in: window)
    }

    func connectProfiles() {
        SearchEngines.shared.load = { [weak self] folder in
            guard let self, let window = self.current?.window else { return }
            self.order("loadProfile", text: folder, in: window)
        }
        SearchEngines.shared.seed = { [weak self] steps, folder in
            guard let self, let window = self.current?.window else { return }
            self.order("seedSiteSearches", text: steps, title: folder, in: window)
        }
        store.onProfileNamesChanged = { [weak self] in
            guard let self else { return }
            for folder in self.kept.keys { self.settle(profile: folder) }
        }
    }
}

private extension DownloadLocation {
    /// The one picked, while it is there.
    func folder(or downloads: URL) -> URL { folderURL(downloads: downloads) { FileManager.default.fileExists(atPath: $0) } }
}

struct ProfileDialogAsk { var change: Bool; var space: UUID? }

struct ProfileDialogState: Encodable {
    var change: Bool
    /// The one to change, or ticked for a new profile.
    var space: UUID?
    /// ProfileSyncNote's line, its middle bold.
    var note: [String]
}
