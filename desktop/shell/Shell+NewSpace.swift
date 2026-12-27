import CraCore
import Foundation

/// Arc's Create a Space page in the sidebar (MainWindowController.beginSpaceCreation). A window with a space of its own keeps the small form.
struct NewSpaceState: Encodable {
    var id: UUID
    var name: String
    var emoji: String
    var symbol: String?
    var image: String?
    var tinted: Bool?
    /// A theme was picked in it: the dock shows its icon, and a dot before.
    var chosen: Bool?
    /// Create Space can be pressed; its colour.
    var ready: Bool
    var button: String
    var profile: UUID?
    var profileName: String
    /// "Default (Google)", then the engines there are; `engine`: the one picked.
    var usual: String
    var engine: String?
    var engines: [SpaceMenuState.Engine]
    /// Create Space was pressed: its animation plays.
    var making: Bool?
}

extension Shell {
    var newSpaceState: NewSpaceState? {
        guard let page = creation else { return nil }
        let draft = page.draft, path = store.profilePath(profile: draft.profile), engines = SearchEngines.shared
        return NewSpaceState(id: page.id, name: draft.title, emoji: draft.icon.emoji, symbol: draft.icon.symbol, image: Self.picture(draft.icon.image), tinted: page.tinted ? true : nil,
                             chosen: draft.themeChosen ? true : nil, ready: draft.canCreate,
                             button: DesktopSpaceCreation.button(theme: draft.theme, systemDark: systemDark, forcedDark: forcedDark, translucent: store.settings.translucentSidebar),
                             profile: draft.profile, profileName: store.profileName(draft.profile),
                             usual: L10n.tr("Default (\(engines.defaultEngine(profilePath: path, legacy: store.settings.searchEngine).name))"), engine: draft.searchEngine,
                             engines: ChromiumSearchEngine.spaceChoices(among: engines.keywords(profilePath: path, custom: store.settings.customSearchEngines)).map { .init(keyword: $0.keyword, name: $0.name) },
                             making: page.making ? true : nil)
    }

    /// New Space…; with `ids`, the rows that go into it once it is made.
    func beginSpaceCreation(with ids: [UUID] = []) {
        guard creation == nil else { return }
        hand.forNewSpace = ids
        leaveLibrary()
        makingSpace = true
        guard !store.isStandalone(window: window) else { return }
        closeTheme()
        commandBar.close()
        let origin = store.focusedSpaceID
        let draft = SpaceCreationDraft(theme: SpaceColorPresets.newSpaceTheme(), profile: SpaceProfiles.forNewSpace(from: store.focusedSpace, profiles: store.profiles))
        creation = .init(draft: draft, origin: origin)
        store.previewTheme(draft.theme, forSpace: origin)
        store.windowsMakingSpace.insert(window)
        if !sidebarVisible, !floating.out { bringSidebarOut() }
    }

    func run(newSpace command: ShellCommand) -> Bool {
        guard var page = creation else { return false }
        let step: DesktopSpaceCreation.Step
        switch command.title {
        case "name": step = .name(command.text ?? "")
        case "profile":
            guard command.id == nil || store.profile(command.id) != nil else { return false }
            step = .profile(command.id)
        case "engine":
            guard command.keyword == nil || newSpaceState?.engines.contains(where: { $0.keyword == command.keyword }) == true else { return false }
            step = .engine(command.keyword)
        case "theme":
            guard !page.making else { return false }
            themeEditor = (page.origin, DesktopThemeEditor(theme: page.draft.theme, forcedDark: forcedDark, lastPage: lastThemePage))
            return true
        case "create": step = .create
        // Its animation has ended.
        case "made":
            guard page.making else { return false }
            finishSpaceCreation(focus: true)
            return true
        default: return false
        }
        guard page.run(step) else { return false }
        if step == .create { themeEditor = nil }
        creation = page
        return true
    }

    /// The icon picker's, on the page's own icon.
    func run(newSpaceIcon command: ShellCommand, picture: Data?) -> Bool {
        guard var page = creation else { return false }
        let icon = SpaceIcon(emoji: command.emoji ?? "", symbol: command.title, image: picture)
        guard page.run(.icon(icon, tinted: command.on == true)) else { return false }
        creation = page
        return true
    }

    /// Cancel or Esc: the space it was opened on is as it was.
    func cancelSpaceCreation() {
        (makingSpace, hand.forNewSpace) = (false, [])
        guard let page = endCreation() else { return }
        if store.focusedSpaceID == page.origin { order("focusPage") }
    }

    /// Another space is open now: the page is left, or its space made behind the one gone to.
    func settleNewSpace() {
        guard let page = creation else { return }
        switch page.left(for: store.focusedSpaceID) {
        case .cancels: cancelSpaceCreation()
        case .makes: finishSpaceCreation(focus: false)
        case nil: break
        }
    }

    /// The page is gone, and the space it was on has its own colours.
    @discardableResult
    func endCreation() -> DesktopSpaceCreation? {
        guard let page = creation else { return nil }
        (creation, themeEditor) = (nil, nil)
        store.endThemePreview(forSpace: page.origin, keep: false)
        store.windowsMakingSpace.remove(window)
        return page
    }

    private func finishSpaceCreation(focus: Bool) {
        guard let page = endCreation() else { return }
        let draft = page.draft, ids = hand.forNewSpace
        (makingSpace, hand.forNewSpace) = (false, [])
        let made = store.createSpace(title: draft.createdTitle, emoji: draft.icon.emoji, symbol: draft.icon.symbol, iconImage: draft.icon.image, tintsIconImage: page.tinted, theme: draft.theme, focus: false).id
        if let profile = draft.profile { store.setProfile(profile, forSpace: made) }
        store.setSearchEngine(draft.searchEngine, forSpace: made)
        if focus { store.focusSpace(made, window: window) }
        if !ids.isEmpty { move(ids, toSpace: made) }
    }
}
