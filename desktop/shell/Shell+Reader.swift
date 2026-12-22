import CraCore
import Foundation

// Reader (MainWindowController+Reader, BrowserManager+Reader): the tab's article over its page, by DesktopReader's scripts.

extension Shared {
    /// After its load the page says how much article it has, and once more a moment later.
    func readerLoads(_ page: UUID, _ on: Bool) {
        guard on || DesktopReader.reads(pages[page]?.browser.currentURL ?? ""), reader.loading(page, on, shown: onScreen.contains(page)),
              let url = pages[page]?.browser.currentURL else { return }
        probeReader(page, at: url, again: true)
    }

    /// The tabs the browser windows show, panes and all.
    private var onScreen: Set<UUID> {
        browsers.values.reduce(into: []) { shown, shell in
            guard let tab = store.selectedTabID(in: store.focusedSpaceID(window: shell.window), window: shell.window) else { return }
            shown.formUnion([tab] + store.paneTabIDs(for: tab))
        }
    }

    /// Pages that loaded in tabs out of sight are looked at as those come on screen.
    func readerShows() {
        for page in reader.due(onScreen) {
            guard let url = pages[page]?.browser.currentURL else { continue }
            probeReader(page, at: url, again: true)
        }
    }

    private func probeReader(_ page: UUID, at url: String, again: Bool) {
        guard reader.looks(page, shown: onScreen.contains(page)) else { return }
        ask(page, ReaderArticle.probeScript) { [weak self] said in
            guard let self, pages[page]?.browser.currentURL == url else { return }
            reader.found(page, score: Double(said))
            guard again, !reader.offers(page) else { return }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(DesktopReader.secondLook))
                if let self, self.pages[page]?.browser.currentURL == url { self.probeReader(page, at: url, again: false) }
            }
        }
    }

    func closeReader(_ page: UUID) {
        guard reader.isOpen(page) else { return }
        reader.closed(page)
        tellEngine("evaluate", id: page, text: DesktopReader.closeScript)
    }
}

extension Shell {
    /// The page, when Reader is over it.
    var readPage: UUID? { little == nil && shownPeek == nil ? store.selectedTabID.flatMap { shared.reader.isOpen($0) ? $0 : nil } : nil }

    var readerButton: Bool? {
        guard little == nil, shownPeek == nil, let tab = store.selectedTabID else { return nil }
        let button = shared.reader.button(tab).shown(store.settings.showReaderButton)
        return button == .none ? nil : button == .open
    }

    var readersState: [PageExtras.Reader]? {
        guard little == nil, let selected = store.selectedTabID else { return nil }
        let open = store.paneTabIDs(for: selected).filter(shared.reader.isOpen)
        let keys = shortcut("readerMode")?.display
        return open.isEmpty ? nil : open.map {
            .init(page: $0, close: L10n.tr("Hide Reader") + (keys.map { " (\($0))" } ?? ""), look: DesktopReader.look(store.settings.reader, dark: shownDark, menu: readerMenu == $0))
        }
    }

    func toggleReader() {
        guard let page = store.selectedTabID, hasPage(page) else { return }
        guard !shared.reader.isOpen(page) else { return closeReader(page) }
        guard DesktopReader.reads(store.item(page)?.tab?.url ?? "") else { return toast(L10n.tr("No article to read on this page")) }
        shared.ask(page, DesktopReader.openScript(store.settings.reader)) { [weak self] said in
            guard let self else { return }
            guard said == "open" else { return toast(L10n.tr("No article to read on this page")) }
            shared.reader.opened(page)
            if store.selectedTabID(in: store.focusedSpaceID(window: window), window: window) == page { order("focusPage") }
        }
    }

    func closeReader(_ page: UUID) {
        if readerMenu == page { readerMenu = nil }
        shared.closeReader(page)
        order("focusPage")
    }

    /// `title` pressed on the Reader of the page `id`: "close", "menu", or a pick of the Aa menu's.
    func run(reader command: ShellCommand) -> Bool {
        guard let page = command.id, let title = command.title, shared.reader.isOpen(page) else { return false }
        switch title {
        case "close": closeReader(page)
        case "menu": readerMenu = readerMenu == page ? nil : page
        case "menuClosed": readerMenu = nil
        default:
            guard let settings = DesktopReader.picking(title, in: store.settings.reader) else { return false }
            store.settings.reader = settings
            for page in shared.pages.keys where shared.reader.isOpen(page) { shared.tellEngine("evaluate", id: page, text: DesktopReader.restyleScript(settings)) }
        }
        return true
    }
}
