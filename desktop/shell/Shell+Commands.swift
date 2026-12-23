import CraCore
import Foundation

/// The menu bar's commands that ask, or need the page or the clipboard (AppDelegate.perform's).
extension Shell {
    static let moreCommands: Set<String> = [
        "copyURLQuote", "pasteAndGo", "editTheme", "renameSpace", "deleteSpace", "muteTab", "resetSpaceTabs", "stayOnTop", "quickActions",
        "setDefaultBrowser", "essentialShortcuts", "shareCra", ChatGPTCommandBar.actionID,
    ]

    func perform(more id: String, current: UUID?) -> Bool {
        guard Self.moreCommands.contains(id) else { return false }
        let standalone = store.isStandalone(window: window)
        switch id {
        case "copyURLQuote":
            if let page = shownPage { copyQuote(from: page, url: shownURL) }
        // The engine tells the clipboard, and whether a field has the keys; from a menu or the bar none has.
        case "pasteAndGo": order("readClipboard", n: pressed ? 1 : 0)
        case "editTheme": if !standalone { openTheme(of: store.focusedSpace) }
        case "renameSpace": if !standalone { rename(space: store.focusedSpace) }
        case "deleteSpace":
            guard !standalone else { break }
            if store.orderedSpaces.count > 1 { delete(space: store.focusedSpace) } else { ask(.lastSpace) { _, _ in } }
        case "muteTab": if let current { _ = act("mute", on: current, to: nil) }
        case "resetSpaceTabs": if !standalone { for tab in pinnedTabsAway { reset(tab) } }
        case "stayOnTop": toggleStayOnTop()
        case "quickActions":
            open(settings: .commandBar)
            showsQuickActions = true
        case "setDefaultBrowser": shared.tellEngine("defaultBrowser", n: 1)
        // On a normal window, as the Mac's.
        case "shareCra":
            guard !standalone, little == nil else {
                shared.perform(id, inBrowserFrom: self)
                break
            }
            sharesCra = true
            order("focusInterface")
        case "essentialShortcuts":
            showsEssentials = true
            order("focusInterface")
        default:
            openBar(.newTab)
            if commandBar.isOpen, ChatGPTCommandBar.newMessage(enabled: store.settings.chatGPTInCommandBar) == .scopedToChatGPT { commandBar.openScoped(to: ChatGPTCommandBar.site) }
        }
        return true
    }

    /// PageCommands.copyURLAsQuote.
    func copyQuote(from page: UUID, url: String) {
        shared.ask(page, "getSelection()") { [weak self] text in
            guard let self else { return }
            guard let quote = CleanURL.quote(text, url: url) else { return self.toast(L10n.tr("Select Text to Copy as a Quote")) }
            self.order("copy", text: quote)
            self.toast(L10n.tr("Copied URL as Quote"))
        }
    }

    /// MainWindowController.pinnedTabsAway.
    var pinnedTabsAway: [UUID] {
        store.tabs(under: store.focusedSpace(window: window).pinnedContainerID).filter { t in t.tab.map { $0.url != $0.savedURL } == true }.map(\.id)
    }

    /// Kept while the window is open, as the Mac's level.
    func toggleStayOnTop() {
        staysOnTop.toggle()
        order("stayOnTop", n: staysOnTop ? 1 : 0)
    }

    /// Why the clipboard is read; the engine answers in the order it was asked.
    enum ClipboardUse { case go, peek, open }

    private func readClipboard(for use: ClipboardUse, pressed: Bool = false) {
        clipboardUses.append(use)
        order("readClipboard", n: pressed ? 1 : 0)
    }

    /// NewTabRowView: Ctrl held over the New Tab row shows what a click would open; `on` nil is that click.
    func run(newTabPaste command: ShellCommand) -> Bool {
        switch command.on {
        case true?:
            guard !peeksClipboard else { return true }
            peeksClipboard = true
            readClipboard(for: .peek)
        case false?: (peeksClipboard, newTabPaste) = (false, nil)
        case nil:
            guard newTabPaste != nil else { return false }
            (peeksClipboard, newTabPaste) = (false, nil)
            readClipboard(for: .open)
        }
        return true
    }

    /// AppDelegate.pasteAndGo. `on`: a field has the keys.
    func paste(_ command: ShellCommand) {
        switch clipboardUses.isEmpty ? .go : clipboardUses.removeFirst() {
        case .go: break
        case .peek:
            guard peeksClipboard else { return }
            newTabPaste = PasteAndGo.line(command.text).map { .init(title: store.isAddress($0, profile: typingProfile) ? L10n.tr("Paste and Go") : L10n.tr("Paste and Search"), text: $0) }
            return
        case .open:
            if let text = PasteAndGo.line(command.text) { openTyped(text) }
            return
        }
        switch PasteAndGo.outcome(typing: command.on == true, clipboard: command.text) {
        case .paste: order("paste")
        case .open(let text):
            guard little != nil else { return openTyped(text) }
            let browser = store.lastNormalWindowID
            if let shell = shared.windows[browser] { shell.within { shell.openTyped(text) } }
            shared.bring(browser, from: self)
        case .nothing: break
        }
    }

    /// CopyURL: the page the command bar's row would open.
    var barCopies: String? {
        let row = commandBar.isOpen && commandBar.result.items.indices.contains(commandBar.selectedIndex) ? commandBar.result.items[commandBar.selectedIndex] : nil
        guard case .commandBarRow(let url) = CopyURL.source(commandBarOpen: commandBar.isOpen, rowURL: row?.url, rowIsPage: row?.isPage == true) else { return nil }
        return CleanURL.withoutTrackers(url)
    }

    /// EssentialShortcutsWindow's rows, with the keys there are here.
    var essentials: [EssentialRow]? {
        guard showsEssentials else { return nil }
        return EssentialShortcuts.rows.map { row in .init(title: row.title, detail: row.detail, keys: shortcut(row.action)?.display.split(separator: "+").map(String.init) ?? []) }
    }

    struct EssentialRow: Encodable { var title, detail: String; var keys: [String] }
}
