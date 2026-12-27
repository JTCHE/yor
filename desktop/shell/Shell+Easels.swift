import CraCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Observation

// Easels (UI/Easel, EaselFiles, EaselShare): each is a file of the Mac's own form, open once for every window that shows it.
// What the pointer does is CraCore's DesktopEaselEditor; the engine only shows live pages.

/// An easel some tab or Peek shows, up to 0.4 s ahead of its file.
@MainActor
@Observable
final class OpenEasel {
    var editor: DesktopEaselEditor
    @ObservationIgnored let file: JSONStore<Easel>
    /// Changed since it opened: one with no file (a tab whose easel was deleted) is written only then.
    @ObservationIgnored var edited = false
    /// How many pictures its live pages have given, by item.
    var shots: [UUID: Int] = [:]

    init(_ easel: Easel, file: JSONStore<Easel>, onCapture: Bool = false) { (editor, self.file) = (.init(easel, onCapture: onCapture), file) }
}

/// An easel on screen in this window.
struct EaselState: Encodable {
    /// The tab, the Peek or the Little Window it is in.
    var page: UUID
    /// Where its pictures are.
    var folder: String
    /// A new number: a new picture of a live page (./easel/<item>.jpg).
    var shots: [String: Int]?
    var board: DesktopEaselEditor.State
}

/// A share link in the making: the interface draws the pictures smaller, as `EaselShareLink` asks for them.
struct EaselShrink: Encodable {
    struct Picture: Encodable, Equatable { var file, path: String; var side: Int }
    var n: Int
    var pictures: [Picture]
}

/// Library ▸ Easels.
struct EaselTiles: Encodable {
    /// The folder that has each easel's pictures, in one named for it.
    var folder: String
    var tiles: [DesktopEasels.Tile]
}

@MainActor
enum EaselFiles {
    static var folder: URL {
        let u = AppPaths.supportDir.appendingPathComponent(SettingsSync.easelsName, isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    static func store(_ id: UUID) -> JSONStore<Easel> {
        _ = folder
        return JSONStore<Easel>("\(SettingsSync.easelsName)/\(id.uuidString).json")
    }
    static func pictures(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString, isDirectory: true) }

    /// Keeps `data` among the easel's pictures; nil when it couldn't.
    static func keep(_ data: Data, ending: String, in id: UUID) -> String? {
        let name = UUID().uuidString + "." + ending, folder = pictures(id)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (try? data.write(to: folder.appendingPathComponent(name))) == nil ? nil : name
    }

    static func copy(_ copies: [DesktopEaselEditor.Copy], from: UUID, to: UUID) {
        guard !copies.isEmpty else { return }
        try? FileManager.default.createDirectory(at: pictures(to), withIntermediateDirectories: true)
        for each in copies { try? FileManager.default.copyItem(at: pictures(from).appendingPathComponent(each.from), to: pictures(to).appendingPathComponent(each.to)) }
    }
}

extension Shared {
    /// Sync's hooks (AppDelegate).
    func startEasels() {
        sync.changeOpenEasel = { [weak self] id, change in self?.changeOpen(easel: id, change) ?? false }
        sync.easelsChanged = { [weak self] removed in
            guard let self else { return }
            // One deleted here that Import brought back saves again.
            let back = easelsDeleted.filter { FileManager.default.fileExists(atPath: EaselFiles.store($0).url.path) }
            easelsDeleted.subtract(back)
            for id in back { if let open = easels[id] { open.editor.replace(with: open.file.load(or: { Easel(id: id) })) } }
            (easelFiles, easelTurn) = (nil, easelTurn + 1)
            for id in removed { closeTabs(ofEasel: id) }
        }
    }

    func open(easel id: UUID) -> OpenEasel {
        if let open = easels[id] { return open }
        let file = EaselFiles.store(id), open = OpenEasel(file.load(or: { Easel(id: id) }), file: file)
        easels[id] = open
        return open
    }

    /// Those no tab, Peek or Little Window has any more are written and let go.
    func settleEasels() {
        guard !easels.isEmpty else { return }
        var used = Set(store.allTabs().compactMap { $0.tab.flatMap { Easel.id(fromURL: $0.url) } })
        for shell in windows.values { used.formUnion(shell.easelPages.map(\.easel)) }
        for (id, open) in easels where !used.contains(id) {
            if open.edited, !easelsDeleted.contains(id) { open.file.saveNow(open.editor.document) }
            easels[id] = nil
        }
        settleLives()
    }

    func flushEasels() {
        for (id, open) in easels where open.edited && !easelsDeleted.contains(id) { open.file.saveNow(open.editor.document) }
    }

    /// EaselCanvasView.changed.
    func changed(_ open: OpenEasel, from before: String) {
        let easel = open.editor.document, id = easel.id
        if easelsDeleted.contains(id) {
            // Drawn on after its file went: the person is making it again.
            guard !FileManager.default.fileExists(atPath: open.file.url.path) else { return }
            easelsDeleted.remove(id)
        }
        open.edited = true
        open.file.save(easel)
        if easelFiles != nil { easelFiles?[id] = (easel, Date()) }
        easelTurn += 1
        guard easel.title != before else { return }
        for tab in store.allTabs() where tab.tab?.url == easel.url { store.updateTab(tab.id, title: easel.title) }
    }

    /// EaselFiles.changeOpen.
    private func changeOpen(easel id: UUID, _ change: (Easel) -> Easel?) -> Bool {
        guard !easelsDeleted.contains(id), let open = easels[id] else { return false }
        let was = open.editor.document
        guard let new = change(was) else { delete(easel: id); return true }
        if new != was {
            open.editor.replace(with: new)
            changed(open, from: was.title)
        }
        return true
    }

    func createEasel() -> Easel {
        let easel = Easel()
        EaselFiles.store(easel.id).saveNow(easel)
        listed(easel)
        return easel
    }

    func listed(_ easel: Easel) {
        if easelFiles != nil { easelFiles?[easel.id] = (easel, Date()) }
        easelTurn += 1
    }

    func delete(easel id: UUID) {
        easelsDeleted.insert(id)
        EaselFolder.remove(id, in: EaselFiles.folder)
        // An edit made just before is written 0.4 s later.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if self?.easelsDeleted.contains(id) == true { EaselFolder.remove(id, in: EaselFiles.folder) }
        }
        easelFiles?[id] = nil
        easelTurn += 1
    }

    /// AppDelegate.closeEasel: its tabs, Peeks and Little Windows.
    func closeTabs(ofEasel id: UUID) {
        easelsDeleted.insert(id)
        let url = Easel(id: id).url
        for shell in windows.values {
            for peek in shell.peeks.all where peek.url == url { shell.forget(peek.id) }
            if shell.littlePage?.url == url { shell.closeLittle() }
        }
        guard let shell = current else { return }
        shell.within { for tab in store.allTabs() where tab.tab?.url == url { shell.close(tab.id) } }
    }

    /// Every easel, the latest edited first.
    var easelList: [Easel] {
        _ = easelTurn
        if easelFiles == nil {
            let files = (try? FileManager.default.contentsOfDirectory(at: EaselFiles.folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var found: [UUID: (Easel, Date)] = [:]
            for url in files where url.pathExtension == "json" {
                guard let data = try? Data(contentsOf: url), let easel = try? decoder.decode(Easel.self, from: data), !easelsDeleted.contains(easel.id) else { continue }
                found[easel.id] = (easel, (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
            }
            // One open is ahead of its file.
            for (id, open) in easels where open.edited && !easelsDeleted.contains(id) { found[id] = (open.editor.document, found[id]?.1 ?? Date()) }
            easelFiles = found
        }
        return (easelFiles ?? [:]).values.sorted { ($0.edited, $0.easel.id.uuidString) > ($1.edited, $1.easel.id.uuidString) }.map(\.easel)
    }

    /// The folders of the pictures some window shows.
    var easelFolders: [String] {
        var ids = Set(windows.values.flatMap { $0.easelPages.map(\.easel) })
        if windows.values.contains(where: { $0.library.page == .easels }) { ids.formUnion(easelList.map(\.id)) }
        if let sharing = easelSharing { ids.insert(sharing.easel.id) }
        ids.formUnion(windows.values.compactMap { $0.captureEditor?.id })
        return ids.map { EaselFiles.pictures($0).path }.sorted()
    }

    // MARK: Live captures (EaselLivePage)

    private struct LiveOrder: Encodable { var url: String; var viewport, area: Easel.Rect }

    /// The engine has a page for each capture shown live on an easel on screen.
    private func settleLives() {
        var wanted: [UUID: (easel: UUID, capture: Easel.Capture, profile: String?)] = [:]
        for shell in windows.values {
            for (page, id) in shell.easelPages {
                for item in easels[id]?.editor.document.items ?? [] {
                    if case .capture(let c) = item.kind, c.live == true, c.canGoLive, Easel.webAddress(c.url) != nil { wanted[item.id] = (id, c, shell.incognito ? nil : profile(ofPage: page, in: shell)) }
                }
            }
        }
        for id in easelLives.keys where wanted[id] == nil {
            easelLives[id] = nil
            easelsPaused.remove(id)
            tellEngine("easelLiveEnd", id: id)
        }
        for (id, live) in wanted where easelLives[id] == nil {
            guard let size = live.capture.viewport, let area = live.capture.area else { continue }
            let at = live.capture.scroll ?? .init(0, 0)
            guard let text = try? encoder.encode(LiveOrder(url: live.capture.url, viewport: .init(x: at.x, y: at.y, width: size.width, height: size.height), area: area)) else { continue }
            easelLives[id] = live.easel
            tellEngine("easelLive", id: id, text: String(decoding: text, as: UTF8.self), profile: live.profile)
        }
        // One scrolled out of every view it is in waits (EaselSheetView.isInView).
        let pages = windows.values.flatMap(\.easelPages)
        easelUnseen = easelUnseen.filter { page, _ in pages.contains { $0.page == page } }
        for (id, easel) in easelLives {
            let seen = pages.contains { $0.easel == easel && easelUnseen[$0.page]?.contains(id) != true }
            guard seen == easelsPaused.contains(id) else { continue }
            if seen { easelsPaused.remove(id) } else { easelsPaused.insert(id) }
            tellEngine("easelLiveSeen", id: id, text: seen ? "1" : "0")
        }
    }

    /// The live cards out of view on `page`.
    func easel(_ page: UUID, unseen ids: Set<UUID>) {
        easelUnseen[page] = ids
        settleLives()
    }

    private func profile(ofPage page: UUID, in shell: Shell) -> String? {
        shell.profileFolder(of: store.item(page) == nil ? shell.peeks[page]?.source ?? store.selectedTabID ?? page : page)
    }

    /// From the engine: a new picture of a live page, a link clicked in one, or that it never came.
    func easelLive(_ command: ShellCommand, from shell: Shell) -> Bool {
        guard let id = command.id, let open = easelLives[id].flatMap({ easels[$0] }) else { return false }
        switch command.title {
        case "shot": open.shots[id, default: 0] += 1
        case "opens":
            guard let url = command.url.flatMap(Easel.webAddress) else { return false }
            shell.openFromEasel(url)
        // It never drew: the card goes back to the screenshot, and the file keeps what the person chose.
        case "failed":
            easelLives[id] = nil
            open.shots[id] = nil
            shell.edit(open) { $0.setLive(false, id) }
        default: return false
        }
        return true
    }
}

extension Shell {
    static let easelGuidesKey = "easelAlignmentGuides", easelLiveToldKey = "easelLiveCaptureTold"
    private static var usesGuides: Bool {
        get { UserDefaults.standard.object(forKey: easelGuidesKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: easelGuidesKey) }
    }

    /// The pages on screen that are easels.
    var easelPages: [(page: UUID, easel: UUID)] {
        func easel(_ page: UUID, _ url: String?) -> (UUID, UUID)? { url.flatMap(Easel.id(fromURL:)).map { (page, $0) } }
        if little != nil { return [littlePage.flatMap { easel($0.id, $0.url) }].compactMap { $0 } }
        return (store.selectedTabID.map(store.paneTabIDs) ?? []).compactMap { easel($0, store.item($0)?.tab?.url) } + [shownPeek.flatMap { easel($0.id, $0.url) }].compactMap { $0 }
    }

    var easelStates: [EaselState]? {
        let pages = easelPages
        guard !pages.isEmpty else { return nil }
        return pages.map { page, id in
            let open = shared.open(easel: id)
            return .init(page: page, folder: EaselFiles.pictures(id).path, shots: open.shots.isEmpty ? nil : Dictionary(uniqueKeysWithValues: open.shots.map { ($0.key.uuidString, $0.value) }),
                         board: open.editor.state(dark: shownDark))
        }
    }

    /// The easel the commands act on.
    var shownEasel: OpenEasel? {
        let shown = shownPage
        return easelPages.first { $0.page == shown }.map { shared.open(easel: $0.easel) }
    }

    func edit(_ open: OpenEasel, _ body: (inout DesktopEaselEditor) -> Void) {
        let title = open.editor.document.title, changes = open.editor.changes
        body(&open.editor)
        if open.editor.changes != changes, !open.editor.onCapture { shared.changed(open, from: title) }
    }

    /// Its own zoom and undo; whether the command was the easel's.
    func perform(easel id: String) -> Bool {
        guard let open = shownEasel else { return false }
        switch id {
        case "zoomIn", "zoomOut", "resetZoom": edit(open) { _ = $0.run(.init(id)) }
        // EaselBrowser's: it has no page.
        case "goForward", "reload", "hardReload", "stop", "print", "savePageAs", "viewSource", "devTools", "jsConsole", "inspectElement", "cast", "find", "findNext", "findPrevious",
             "useSelectionForFind", "jumpToSelection", "pictureInPicture", "muteTab", "copyURLQuote": break
        default: return false
        }
        return true
    }

    /// Ctrl+Z over an easel undoes there, and never a closed tab.
    func undoesInEasel() -> Bool {
        guard let open = captureEditor?.open == true ? captureEditor?.easel : shownEasel else { return false }
        edit(open) { _ = $0.run(.init("undo")) }
        return true
    }

    /// EaselHooks.openURL: a new tab in a normal window.
    func openFromEasel(_ url: String) {
        guard little != nil || incognito else { store.createTab(url: url, select: true); return }
        let browser = store.lastNormalWindowID
        store.createTab(url: url, select: true, window: browser)
        shared.bring(browser, from: self)
    }

    func newEasel() {
        guard !incognito else { return }
        let easel = shared.createEasel()
        leaveLibrary()
        store.createTab(url: easel.url, title: easel.title, select: true, window: window)
        order("focusInterface")
    }

    // MARK: From the interface

    func run(easel command: ShellCommand) -> Bool {
        guard let event = command.easel else { return false }
        if event.act == "shrunk" { return shared.shrunk(event) }
        guard let page = command.id, let open = easel(in: page) else { return false }
        let id = open.editor.document.id
        let point = event.x.flatMap { x in event.y.map { Easel.Point(x, $0) } }
        switch event.act {
        case "unseen":
            shared.easel(page, unseen: Set((event.text ?? "").split(separator: " ").compactMap { UUID(uuidString: String($0)) }))
            return true
        // `text`: what the clipboard has of ours.
        case "paste":
            guard let clip = shared.easelClip, clip.token == event.text else { return false }
            var copies: [DesktopEaselEditor.Copy] = []
            edit(open) { copies = $0.paste(clip.items, from: clip.easel) }
            EaselFiles.copy(copies, from: clip.easel, to: id)
            return true
        case "picture":
            guard let data = event.text.flatMap({ Data(base64Encoded: $0) }) else { return false }
            return add(picture: data, to: open, at: point)
        default: break
        }
        var effects: [DesktopEaselEditor.Effect]?
        edit(open) { effects = $0.run(event, guides: Self.usesGuides) }
        guard let effects else { return false }
        for effect in effects { run(effect, on: open, page: page, event) }
        if event.act == "link", let url = event.text.flatMap(Easel.webAddress), let card = open.editor.selected { fill(card, url, on: open) }
        return true
    }

    private func run(_ effect: DesktopEaselEditor.Effect, on open: OpenEasel, page: UUID, _ event: DesktopEaselEditor.Event) {
        switch effect {
        case .open(let url): openFromEasel(url)
        case .pickPicture:
            easelPicking = page
            order("pickFile")
        case .askLive(let id):
            guard !UserDefaults.standard.bool(forKey: Self.easelLiveToldKey) else { return edit(open) { $0.setLive(true, id) } }
            ask(.easelLive) { [weak self] n, _ in
                guard n == 0 else { return }
                UserDefaults.standard.set(true, forKey: Self.easelLiveToldKey)
                self?.edit(open) { $0.setLive(true, id) }
            }
        case .askAltText(let id):
            let now = open.editor.document.items.first { $0.id == id }?.altText ?? ""
            ask(.altText(now)) { [weak self] n, text in if n == 0 { self?.edit(open) { $0.setAltText(text, id) } } }
        case .clickLive(let id, let p): shared.tellEngine("easelLiveClick", id: id, text: "\(p.x) \(p.y)")
        case .copy(let cutting):
            // The interface put `text` on the clipboard, to know this clip by.
            shared.easelClip = .init(token: event.text ?? "", easel: open.editor.document.id, items: open.editor.copied.items)
            if cutting { edit(open) { $0.deletePicked() } }
        case .paste: order("paste", n: 1)
        case .copyPictures(let copies): EaselFiles.copy(copies, from: open.editor.document.id, to: open.editor.document.id)
        case .copyText(let text): order("copy", text: text)
        case .toggleGuides: Self.usesGuides.toggle()
        }
    }

    @discardableResult
    private func add(picture data: Data, to open: OpenEasel, at point: Easel.Point?) -> Bool {
        guard let size = PictureSize(data), let name = EaselFiles.keep(data, ending: size.ending, in: open.editor.document.id) else { return false }
        edit(open) { $0.addPicture(name, width: size.width, height: size.height, at: point) }
        return true
    }

    /// The file chosen for the picture tool; nil: it was asked for by something else.
    func pickedForEasel(_ path: String) -> Bool? {
        guard let page = easelPicking else { return nil }
        easelPicking = nil
        guard let open = easel(in: page), let data = try? Data(contentsOf: URL(fileURLWithPath: path, isDirectory: false)) else { return false }
        return add(picture: data, to: open, at: nil)
    }

    private func fill(_ card: UUID, _ url: String, on open: OpenEasel) {
        let easel = open.editor.document.id
        EaselLinkFetcher.fetch(url) { [weak self] meta, picture, icon in
            guard let self, let meta, !shared.easelsDeleted.contains(easel) else { return }
            let kept = [picture, icon].map { $0.flatMap { EaselFiles.keep($0.data, ending: $0.ending, in: easel) } }
            edit(open) { $0.fill(card, with: meta, image: kept[0], icon: kept[1]) }
        }
    }

    // MARK: Library ▸ Easels

    var easelTiles: EaselTiles { .init(folder: EaselFiles.folder.path, tiles: DesktopEasels.tiles(shared.easelList, query: library.query)) }

    /// The Library's commands on easels; nil: not one of them.
    func run(easels command: ShellCommand) -> Bool? {
        guard let action = command.title, ["easelOpen", "easelShare", "easelDelete"].contains(action) else { return nil }
        guard let id = command.id, shared.easelList.contains(where: { $0.id == id }) else { return false }
        switch action {
        case "easelOpen":
            let easel = Easel(id: id)
            // In a Peek over the tab, the Library staying; with no tab to be over, in one of its own.
            guard let tab = store.selectedTabID, !easelPages.contains(where: { $0.easel == id }) else {
                if let tab = store.allTabs().first(where: { $0.tab?.url == easel.url }) { store.selectTab(tab.id) } else { store.createTab(url: easel.url, title: shared.open(easel: id).editor.document.title, select: true, window: window) }
                return true
            }
            openPeek(easel.url, from: tab)
        case "easelShare": share(easel: id)
        default: ask(.deleteEasel) { [weak self] n, _ in
            guard n == 0, let shared = self?.shared else { return }
            shared.closeTabs(ofEasel: id)
            shared.delete(easel: id)
        }
        }
        return true
    }

    // MARK: Sharing (EaselShare)

    func share(easel id: UUID) {
        let easel = shared.easels[id]?.editor.document ?? EaselFiles.store(id).load(or: { Easel(id: id) })
        guard !easel.items.isEmpty else { return toast(L10n.tr("This Easel Is Empty")) }
        let make = { [weak self] in
            guard let self else { return }
            shared.shrink(easel) { [weak self] made in
                guard let self else { return }
                guard let made else { return toast(L10n.tr("This Easel Is Too Big to Share")) }
                order("copy", text: made.link)
                toast(made.fit == .dropped ? L10n.tr("Copied Easel URL, Without Its Pictures") : L10n.tr("Copied Easel URL"))
            }
        }
        guard !UserDefaults.standard.bool(forKey: Self.skipsShareWarningKey) else { return make() }
        ask(.shareLink(kind: "Easel")) { [weak self] n, _ in
            guard n == 0 else { return }
            if self?.dialogSuppressed == true { UserDefaults.standard.set(true, forKey: Self.skipsShareWarningKey) }
            make()
        }
    }

    /// EaselShare.offer: `cra-easel:`, from a page or another program.
    func offerEasel(_ link: String) {
        let (dialog, received) = DesktopEasels.offer(link)
        ask(dialog) { [weak self] n, _ in
            guard n == 0, let self, let received else { return }
            let id = received.easel.id
            var written = Set<String>()
            for (name, data) in received.pictures where Easel.isPlainFileName(name) && PictureSize(data) != nil {
                try? FileManager.default.createDirectory(at: EaselFiles.pictures(id), withIntermediateDirectories: true)
                if (try? data.write(to: EaselFiles.pictures(id).appendingPathComponent(name))) != nil { written.insert(name) }
            }
            let easel = DesktopEasels.adding(received.easel, written: written)
            guard EaselFolder.saveShared(easel, to: EaselFiles.store(id), pictures: EaselFiles.pictures(id)) else {
                // Once this one is down.
                Task { @MainActor [weak self] in self?.ask(.easelNotAdded) { _, _ in } }
                return
            }
            shared.listed(easel)
            store.createTab(url: easel.url, title: easel.title, select: true, window: incognito || little != nil ? store.lastNormalWindowID : window)
            toast(L10n.tr("Easel Added"))
        }
    }
}

/// Items copied on an easel. The clipboard has the token.
struct EaselClip {
    var token: String
    var easel: UUID
    var items: [Easel.Item]
}

struct EaselSharing {
    typealias Made = (link: String, fit: EaselShareLink.PictureFit)
    var n: Int
    var easel: Easel
    var asked: [EaselShrink.Picture]
    var pictures: [String: Data] = [:]
    var done: @MainActor (Made?) -> Void
}

extension Shared {
    /// Has the interface draw each picture at every size a link may need, then makes the link off the main thread.
    func shrink(_ easel: Easel, _ done: @escaping @MainActor (EaselSharing.Made?) -> Void) {
        let folder = EaselFiles.pictures(easel.id)
        easelShares += 1
        let n = easelShares
        easelSharing = .init(n: n, easel: easel, asked: DesktopEasels.requests(easel).map { .init(file: $0.file, path: folder.appendingPathComponent($0.file).path, side: $0.side) }, done: done)
        guard easelSharing?.asked.isEmpty == false else { return finishShare() }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(20))
            if self?.easelSharing?.n == n { self?.finishShare() }
        }
    }

    var easelShrink: EaselShrink? { easelSharing.map { .init(n: $0.n, pictures: $0.asked) } }

    /// `n`: the share, `at`: the side, `item`-less `text` "file|base64", empty when it doesn't draw.
    func shrunk(_ event: DesktopEaselEditor.Event) -> Bool {
        guard var sharing = easelSharing, sharing.n == event.n, let parts = event.text?.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false), parts.count == 2,
              let side = event.at?.first.map({ Int($0) }), let i = sharing.asked.firstIndex(where: { $0.file == parts[0] && $0.side == side }) else { return false }
        sharing.asked.remove(at: i)
        if let data = Data(base64Encoded: String(parts[1])), !data.isEmpty { sharing.pictures["\(side)|\(parts[0])"] = data }
        easelSharing = sharing
        if sharing.asked.isEmpty { finishShare() }
        return true
    }

    private func finishShare() {
        guard let sharing = easelSharing else { return }
        easelSharing = nil
        let easel = sharing.easel, pictures = sharing.pictures, done = sharing.done
        Task.detached(priority: .userInitiated) {
            let made = EaselShareLink.link(for: easel) { pictures["\($0.side)|\($0.file)"] }
            await MainActor.run { done(made) }
        }
    }
}

/// EaselServices.swift's: the head of the page for its og: tags, then its picture and icon; no cookies, nothing else sent.
enum EaselLinkFetcher {
    struct Picture: Sendable { var data: Data; var ending: String }
    static let maxImageBytes = 5 * 1024 * 1024
    #if os(Windows)
    private static let system = "Windows NT 10.0; Win64; x64"
    #else
    private static let system = "X11; Linux x86_64"
    #endif
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.timeoutIntervalForRequest = 10
        c.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (\(system)) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36", "Accept": "text/html,application/xhtml+xml"]
        return URLSession(configuration: c)
    }()

    static func fetch(_ url: String, done: @escaping @MainActor @Sendable (EaselLinkMetadata?, Picture?, Picture?) -> Void) {
        guard let address = URL(string: url) else { return }
        get(address) { data, response in
            guard let data, (200..<400).contains(response?.statusCode ?? 0) else {
                Task { @MainActor in done(nil, nil, nil) }
                return
            }
            let meta = EaselLinkMetadata.parse(html: String(decoding: data.prefix(EaselLinkMetadata.maxBytes), as: UTF8.self), url: response?.url?.absoluteString ?? url)
            picture(meta.image) { image in
                picture(meta.icon) { icon in
                    Task { @MainActor in done(meta, image, icon) }
                }
            }
        }
    }

    private static func get(_ url: URL, _ done: @escaping @Sendable (Data?, HTTPURLResponse?) -> Void) {
        session.dataTask(with: url) { data, response, _ in done(data, response as? HTTPURLResponse) }.resume()
    }

    private static func picture(_ address: String?, _ done: @escaping @Sendable (Picture?) -> Void) {
        guard let url = address.flatMap(URL.init(string:)), ["http", "https"].contains(url.scheme) else { return done(nil) }
        get(url) { data, _ in
            guard let data, data.count <= maxImageBytes else { return done(nil) }
            // A site's /favicon.ico.
            let ending = PictureSize(data)?.ending ?? (data.starts(with: [0, 0, 1, 0]) ? "ico" : nil)
            done(ending.map { .init(data: data, ending: $0) })
        }
    }
}
