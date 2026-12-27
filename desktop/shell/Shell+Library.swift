import CraCore
import Foundation

/// The Library in the sidebar's place (LibraryView): its page's search, filter and rows. The Spaces page draws `spaces`.
struct LibraryState: Encodable {
    struct Page: Encodable { var id: LibraryPage; var title: String }
    struct Row: Encodable {
        var id: String
        var title: String
        var detail: String
        /// An archived tab's address.
        var url: String?
        var download: DownloadsState.Row?
        /// A running download's speed.
        var tip: String?
    }
    struct Day: Encodable { var day: String; var rows: [Row] }
    struct Filter: Encodable { var title: String; var questions: [DesktopLibrary.Question] }
    struct Empty: Encodable { var title: String; var detail: String? }

    var page: LibraryPage
    var pages: [Page]
    /// It took the place of a hidden sidebar.
    var fromHidden: Bool
    var prompt: String
    var query: String
    var hasFilter: Bool
    var filterActive: Bool
    /// The filter's panel, in the search's place.
    var filter: Filter?
    var days: [Day]
    /// There are rows past these.
    var more: Bool
    var empty: Empty?
    /// Those of the downloads a click previews, in their order.
    var pictures: [MediaState.File]?
    var canClear: Bool
    var media: MediaState?
    var boosts: [DesktopBoosts.Row]?
    var easels: EaselTiles?
    /// A left press on the page beside leaves it.
    var besideLeaves: Bool?
}

extension LibraryPage: @retroactive Encodable {}

extension Shell {
    var libraryState: LibraryState? {
        guard let page = library.page else { return nil }
        let now = Date()
        var days: [LibraryState.Day] = [], more = false, any = false, files: [MediaLibrary.File] = [], boosts: [DesktopBoosts.Row]?, easels: EaselTiles?
        switch page {
        case .archive:
            let shown = store.shownArchive.lazy.filter { self.library.shows($0) }.prefix(library.room + 1).map { $0 }
            more = shown.count > library.room
            any = !store.shownArchive.isEmpty
            days = DesktopLibrary.byDay(shown.prefix(library.room), now: now, date: \.archivedAt).map { day, tabs in
                .init(day: day, rows: tabs.map { .init(id: $0.id.uuidString, title: $0.item.displayTitle, detail: SuggestionEngine.humanURL($0.item.tab?.url ?? ""), url: $0.item.tab?.url) })
            }
        case .downloads:
            let shown = libraryDownloads.filter(library.shows)
            more = shown.count > library.room
            any = !downloads.entries.isEmpty || !downloads.live.isEmpty
            days = DesktopLibrary.byDay(shown.prefix(library.room), now: now, date: \.date).map { day, rows in
                .init(day: day, rows: rows.map { row in
                    var tip: String?
                    if case .live(let l) = row, l.running { tip = DownloadRow.speedText(l.bytesPerSecond).map { DesktopLanguage.line($0) } }
                    return .init(id: row.id, title: row.name, detail: downloads.libraryLine(row, now: now), download: downloadRow(row, now: now), tip: tip)
                })
            }
        case .media where store.settings.mediaLibraryEnabled:
            let shown = mediaFiles ?? []
            more = shown.count > library.room
            files = Array(shown.prefix(library.room))
        case .easels: easels = easelTiles
        case .boosts: boosts = DesktopBoosts.rows(BoostStore.shared.boosts, query: library.query)
        default: break
        }
        let empty = page == .easels ? easels?.tiles.isEmpty == true ? DesktopEasels.empty(any: !shared.easelList.isEmpty) : nil : page == .boosts ? boosts?.isEmpty == true ? DesktopBoosts.empty(any: !BoostStore.shared.boosts.isEmpty) : nil : page == .media ? mediaContent == .nothing ? DesktopMedia.empty(scanned: [], query: library.query) : mediaFiles.flatMap { $0.isEmpty && store.settings.mediaLibraryEnabled ? DesktopMedia.empty(scanned: $0, query: library.query) : nil }
            : days.isEmpty && page != .spaces ? library.empty(any: any) : nil
        let questions = library.filtering ? library.questions(spaces: store.spaceOrder.compactMap { store.space($0).map { ($0.id, $0.title) } },
                                                              profiles: [("Default", store.profileName(nil))] + store.profiles.map { ($0.directoryName, $0.name) }) : nil
        return .init(page: page, pages: DesktopLibrary.offered(incognito: incognito).map { .init(id: $0, title: $0.title) }, fromHidden: !sidebarVisible,
                     prompt: page.searchPrompt, query: library.query, hasFilter: library.hasFilter, filterActive: library.filterActive,
                     filter: questions.map { .init(title: page == .archive ? L10n.tr("Filter Archived Tabs") : L10n.tr("Filter Downloads…"), questions: $0) },
                     days: days, more: more, empty: empty.map { .init(title: $0.title, detail: $0.detail) }, pictures: page == .downloads ? libraryPictures.map { MediaState.File($0, now: now) } : nil, canClear: !store.shownArchive.isEmpty,
                     media: mediaState(files, now: now), boosts: boosts, easels: easels,
                     besideLeaves: LibraryClickBeside.leaves(setting: store.settings.libraryClickBesideCloses, libraryOpen: true, button: .left, control: false, place: .page,
                                                             sheetOrMenuOpen: false, commandBarOpen: false, broughtCraForward: false) ? true : nil)
    }

    /// The pictures among the rows told. One in a cloud's care opens in its app, as its row's picture isn't read either.
    var libraryPictures: [MediaLibrary.File] {
        DownloadPreview.pictures(in: Array(libraryDownloads.filter(library.shows).prefix(library.room))).filter { FilesOnDisk.shared.state($0.path) == .here }
    }

    var libraryDownloads: [DownloadList.Listed] { downloads.library(query: library.query, fileExists: Self.onDisk) }

    /// `toggle`: again on the page shown, it leaves (LibraryShortcut).
    func openLibrary(_ page: LibraryPage?, toggle: Bool) {
        let was = library.page
        if toggle { library.toggle(page, incognito: incognito) } else if let page { library.show(page, incognito: incognito) }
        guard library.page != was else { return }
        if library.page == nil { return order("focusPage") }
        guard was == nil else { return }
        commandBar.close()
        downloadsNow = nil
        FilesOnDisk.shared.refresh()
        keyRing = nil
        order("focusInterface")
    }

    /// `focusingPage`: false under a bar still open, which gives the page the keys as it closes.
    func leaveLibrary(focusingPage: Bool = true) {
        guard library.page != nil else { return }
        library.leave()
        if focusingPage { order("focusPage") }
    }

    /// A pick in the bar with another tab or space on screen after it closes the Library, which is over the tab list
    /// (LibraryCommandBarPick; MainWindowController.closeLibrary(shownBefore:picked:)).
    func closeLibrary(shownBefore before: CommandBarClosing.Shown, picked: UUID? = nil) {
        guard LibraryCommandBarPick.closesLibrary(shownBefore: before, now: shownNow, picked: picked) else { return }
        leaveLibrary(focusingPage: !commandBar.isOpen)
    }

    func run(library command: ShellCommand) -> Bool {
        if let done = run(media: command) ?? run(easels: command) { return done }
        switch command.title {
        case "open": openLibrary(nil, toggle: true)
        case "show":
            guard let page = command.url.flatMap(LibraryPage.init), DesktopLibrary.offered(incognito: incognito).contains(page) else { return false }
            openLibrary(page, toggle: false)
        case "leave": leaveLibrary()
        case "search": library.search(command.url ?? "")
        case "more": library.more()
        case "filter": library.filter(command.on == true)
        case "chip":
            guard let chip = command.url else { return false }
            library.pick(chip)
        case "restore":
            guard let id = command.id else { return false }
            return restore(archived: id)
        // MainWindowController.sidebarActions.previewArchived. A tab with no page to show is restored.
        case "preview":
            guard let id = command.id, let archived = store.shownArchive.first(where: { $0.id == id }) else { return false }
            guard let url = archived.previewURL else { return restore(archived: id) }
            // A Peek is over a tab: with none on screen the page has one of its own.
            if let tab = store.selectedTabID { openPeek(url, from: tab, fromLibrary: true) } else {
                store.createTab(url: url, title: archived.item.displayTitle, select: true, window: window)
                leaveLibrary()
            }
        // The toast's click.
        case "view":
            guard let id = command.id, store.item(id)?.isTab == true else { return false }
            toastText = nil
            leaveLibrary()
            store.selectTab(id)
        case "remove":
            guard let id = command.id else { return false }
            store.removeFromArchive(id)
        case "copyLink":
            guard let url = store.shownArchive.first(where: { $0.id == command.id })?.item.tab?.url else { return false }
            order("copy", text: CleanURL.withoutTrackers(url))
        case "openFolder": order("openFile", text: DownloadsFolder.current.path)
        case "moveSpace":
            guard let id = command.id, store.space(id) != nil, let n = command.n, store.spaceOrder.indices.contains(n) else { return false }
            store.moveSpace(id, to: n)
        default: return false
        }
        return true
    }

    /// MainWindowController.sidebarActions.restoreArchived: to the place Air Traffic Control names, else where it was closed.
    private func restore(archived id: UUID) -> Bool {
        guard store.shownArchive.contains(where: { $0.id == id }) else { return false }
        let route = routeArchived(id)
        if route.opened { return true }
        opens(in: spaceRestoring(id, into: route.space)) { [weak self] in
            guard let self, let tab = store.restoreArchived(id, select: false, into: route.space) else { return }
            toast(TabRestoredToast.text(spaceTitle: store.spaceID(ofItem: tab.id).flatMap(store.space)?.title ?? ""), shows: tab.id)
        }
        return true
    }
}
