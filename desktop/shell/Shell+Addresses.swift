import CraCore
import Foundation

/// yor:// links of other programs and of pages (DesktopAddress).
extension Shell {
    /// `fromPage`: a web page's, which a click followed.
    func open(yorLink url: String, fromPage: Bool) -> Bool {
        guard let address = DesktopAddress.outside(url, fromPage: fromPage) else { return false }
        let window = store.lastNormalWindowID
        switch address {
        case .page(let page):
            store.activeWindowID = window
            store.createTab(url: page, select: true, window: window, fresh: true)
            shared.bring(window, from: self)
        case .place(let id): shared.perform(id, inBrowserFrom: self)
        case .commandBar(let query, let editing):
            if let shell = shared.windows[window] {
                shell.within {
                    // With the bar already open a new query is the next keystroke, not a new session.
                    if !(shell.commandBar.isOpen && query != nil) { shell.openBar(editing ? .editURL : .newTab) }
                    if let query { shell.commandBar.setQuery(query) }
                }
            }
            shared.bring(window, from: self)
        case .dismiss: shared.windows[window]?.commandBar.close()
        case .open(let page, let asked, let background, let little):
            // An unknown or incognito space's opens where it would without one.
            let space = asked.flatMap { store.space($0) != nil && !store.isIncognito(space: $0) ? $0 : nil }
            if little {
                shared.openLittle(page, space: space, from: self, outside: !fromPage)
                break
            }
            let window = space.map(shared.browserWindow) ?? window
            if !background { store.activeWindowID = window }
            let tab = store.createTab(url: page, in: space, select: !background, window: window, fresh: true).id
            if background {
                store.markUnread(tab, true)
                order("load", id: tab)
            } else { shared.bring(window, from: self) }
        }
        return true
    }
}
