import CraCore
import Foundation

/// Picture in Picture (BrowserManager's): CraCore says when, the engine asks the pages and has the window.
extension Shared {
    /// After every change told: the tabs that went out of sight, or came back.
    func settlePictures() {
        let now = browsers.mapValues { shell in
            let space = store.focusedSpaceID(window: shell.window)
            return DesktopPictureInPicture.Screen(space: space, tabs: Set(store.selectedTabID(in: space, window: shell.window).map(store.paneTabIDs) ?? []))
        }
        let asks = pictures.shows(now, alsoOnSpaceSwitch: store.settings.autoPictureInPictureOnSpaceSwitch) { id in
            // A call's window is Chrome's own to open.
            guard let url = store.item(id)?.tab?.url, !capturing.contains(id) else { return false }
            return store.settings.allowsAutoPictureInPicture(url: url)
        }
        asks.forEach(run)
    }

    func togglePicture(_ page: UUID) { run(pictures.toggle(page)) }

    /// From the engine.
    func picture(_ command: ShellCommand) -> Bool {
        guard let id = command.id else { return false }
        if command.do == .pictureFound, answered(command.title) { return true }
        if command.do == .pictureFound {
            if let next = pictures.answered(id, command.title, audible: audible.contains(id)) { run(next) }
        } else if command.on == true {
            if let next = pictures.entered(id) { run(next) }
        } else { pictures.left(id) }
        return true
    }

    private func run(_ ask: DesktopPictureInPicture.Ask) {
        func script(_ automatic: Bool, _ request: Bool) -> String { PictureInPictureRequest.script(engine: .chromium, automatic: automatic, request: request) }
        switch ask {
        case .look(let id, let automatic): tellEngine("pictureLook", id: id, text: script(automatic, false))
        case .request(let id, let automatic): tellEngine("pictureRequest", id: id, text: script(automatic, true))
        case .frames(let id, let automatic): tellEngine("pictureRequest", id: id, text: script(automatic, true), n: 1)
        case .exit(let id): tellEngine("pictureExit", id: id)
        }
    }
}
