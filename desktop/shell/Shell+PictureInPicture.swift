import CraCore
import Foundation

/// Picture in Picture (BrowserManager's): CraCore says when, the engine asks the pages and has the window.
extension Shared {
    /// The window dragged past the screen's edge stays there but for a strip (PictureInPictureTuck): the engine moves it.
    func startPictureTucks() {
        watch({ $0.store.settings.pictureInPictureTucksAway }) { [weak self] in self?.tellEngine("pictureTucks", n: $0 ? 1 : 0) }
    }

    /// What the tabs that went out of sight, or came back, are asked once that is told. None of them has a card meanwhile (#1818).
    func pictureAsks() -> [DesktopPictureInPicture.Ask] {
        let now = browsers.mapValues { shell in
            let space = store.focusedSpaceID(window: shell.window)
            return DesktopPictureInPicture.Screen(space: space, tabs: Set(store.selectedTabID(in: space, window: shell.window).map(store.paneTabIDs) ?? []), covered: shell.covered)
        }
        let asks = pictures.shows(now, alsoOnSpaceSwitch: store.settings.autoPictureInPictureOnSpaceSwitch, isCall: { capturing.contains($0) }) { id, covered in
            // A quiet page behind another program is asked nothing (hasAutoPiPCandidate).
            guard let url = store.item(id)?.tab?.url, !behindLock(id), !covered || audible.contains(id) || capturing.contains(id) else { return false }
            return store.settings.allowsAutoPictureInPicture(url: url)
        }
        for case .look(let id, true) in asks where player.entry(id) != nil {
            player.awaitsPicture(id, true)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(SidebarPlayerCards.pictureInPictureWait))
                self?.stopsAwaiting(id)
            }
        }
        return asks
    }

    private func stopsAwaiting(_ id: UUID) { if player.entry(id) != nil { player.awaitsPicture(id, false) } }

    func togglePicture(_ page: UUID) { run(pictures.toggle(page)) }

    /// From the engine.
    func picture(_ command: ShellCommand) -> Bool {
        guard let id = command.id else { return false }
        if command.do == .pictureLines {
            tellEngine("pictureCaption", id: id, text: PictureInPictureCaptions.line(from: command.title ?? ""))
        } else if command.do == .pictureFound {
            if let next = pictures.answered(id, command.title, audible: audible.contains(id)) { run(next) } else { stopsAwaiting(id) }
        } else if command.on == true {
            player.pictureInPicture(id, true)
            // Out as its space locked.
            if behindLock(id), !capturing.contains(id) { tellEngine("pictureExit", id: id) }
            if let next = pictures.entered(id) { run(next) }
            // Its subtitles, for as long as it is out.
            tellEngine("pictureLines", id: id, text: DesktopPictureCaptions.said, n: DesktopPictureCaptions.interval)
        } else {
            pictures.left(id).forEach(run)
            player.pictureInPicture(id, false)
        }
        return true
    }

    func run(_ ask: DesktopPictureInPicture.Ask) {
        func script(_ automatic: Bool, _ request: Bool) -> String { PictureInPictureRequest.script(engine: .chromium, automatic: automatic, request: request) }
        switch ask {
        case .look(let id, let automatic): tellEngine("pictureLook", id: id, text: script(automatic, false))
        case .request(let id, let automatic): tellEngine("pictureRequest", id: id, text: script(automatic, true))
        case .frames(let id, let automatic): tellEngine("pictureRequest", id: id, text: script(automatic, true), n: 1)
        case .exit(let id): tellEngine("pictureExit", id: id)
        case .call(let id): tellEngine("callHidden", id: id)
        case .callShown(let id):
            tellEngine("callShown", id: id)
            // Its page may open its window only now.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1))
                if self?.pictures.isOnScreen(id) == true { self?.tellEngine("callShown", id: id) }
            }
        case .later:
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard let self else { return }
                pictures.waited().forEach(run)
            }
        }
    }
}
