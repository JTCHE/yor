import CraCore
import Foundation

/// A sheet over a window (AppDialog), one at a time.
struct Asking {
    var dialog: DesktopDialog
    /// The default button takes no press yet.
    var held: Bool
    /// The engine's number for the install it asks about.
    var install: Int?
    /// Its number for the "Save password?" it asks.
    var password: Int?
    /// Ctrl+Q again is its first button.
    var quits = false
    /// The pressed button, nil when it went without one, and the field's text.
    var answer: @MainActor (Int?, String) -> Void
}

extension Shell {
    /// Asks over this window. False, and `answer` is never called, while it has a sheet up.
    @discardableResult
    func ask(_ dialog: DesktopDialog, install: Int? = nil, password: Int? = nil, quits: Bool = false, answer: @escaping @MainActor (Int?, String) -> Void) -> Bool {
        guard asking == nil else { return false }
        asking = Asking(dialog: dialog, held: dialog.holds > 0, install: install, password: password, quits: quits, answer: answer)
        asked += 1
        guard dialog.holds > 0 else { return true }
        let mine = asked
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(dialog.holds))
            if let self, self.asked == mine { self.asking?.held = false }
        }
        return true
    }

    /// Takes the sheet down with the button at `n`, or none.
    @discardableResult
    func answer(_ n: Int?, input: String = "") -> Bool {
        guard let now = asking, n.map({ now.dialog.takes($0, input: input, held: now.held) }) ?? true else { return false }
        asking = nil
        now.answer(n, input)
        return true
    }

    func run(dialog command: ShellCommand) -> Bool {
        switch command.do {
        case .dialog:
            dialogAddress = command.url ?? ""
            dialogSuppressed = command.on == true
            return command.n != nil && answer(command.n, input: command.title ?? "")
        // From the engine, which shows Chromium's own dialog when this is false.
        case .installAsked:
            guard let n = command.n, let dialog = command.install?.dialog else { return false }
            return ask(dialog, install: n) { [shared] button, _ in shared.tellEngine("answerInstall", text: button == 0 ? "add" : "cancel", n: n) }
        case .installWithdrawn:
            guard let n = command.n, asking?.install == n else { return false }
            asking = nil
            return true
        default: return false
        }
    }

    /// AppDelegate.confirmDeleteSpace: an empty space goes without a question.
    func delete(space: Space) {
        // Its question counts tabs, and only their owner may let them go.
        guard !store.isLocked(space: space.id) else { return shared.unlock(space: space.id, over: self) { [weak self] in self?.delete(space: space) } }
        let count = { (id: UUID) in self.store.item(id)?.children.count ?? 0 }
        guard SpaceDeletion.asksFirst(pinned: count(space.pinnedContainerID), today: count(space.todayContainerID), favorites: count(space.favoritesContainerID),
                                      sharedFavorites: store.settings.sharedFavorites) else {
            if store.deleteEmptySpace(space.id) { toast([L10n.tr("Space deleted! Use"), "Ctrl+Z", L10n.tr("to undo.")].joined(separator: " "), keys: "Ctrl+Z") }
            return
        }
        ask(.deleteSpace(space.title)) { [weak self] n, _ in if n == 0 { self?.store.deleteSpace(space.id) } }
    }

    /// Rename…: in its row, or in a sheet for a favorite, which has none.
    func rename(tab id: UUID) {
        guard TabRenameDialog.asks(isFavorite: store.isFavorite(id)), let shown = store.item(id)?.displayTitle else { return renaming = id }
        ask(.renameTab(shown)) { [weak self] n, input in
            guard n == 0, let self, let now = self.store.item(id),
                  case .rename(let name) = TabRenameDialog.outcome(input, shown: shown, hasOwnName: now.title != nil) else { return }
            self.store.rename(id, to: name)
        }
    }

    /// Ctrl+Q, unless another command has it.
    func quits(_ press: DesktopKeys.Press) -> Bool {
        press == quitKeys
    }
    var quitKeys: DesktopKeys.Press? {
        let press = DesktopKeys.press(for: KeyChord(key: "q", modifiers: KeyChord.Modifiers.command.rawValue))
        return bindings.actions.contains { a in offers(a.id) && a.shortcuts.contains { DesktopKeys.press(for: $0) == press } } ? nil : press
    }

    func quit() {
        if let now = asking {
            if now.quits { answer(0) }
            return
        }
        let prompt = QuitPrompt.on(source: .appMenu, downloadsRunning: (shared.downloads.live + shared.incognitoDownloads.live).contains { $0.running },
                                   warnBeforeQuitting: store.settings.warnBeforeQuitting)
        guard let dialog = DesktopDialog.quit(prompt) else { return shared.tellEngine("quit") }
        ask(dialog, quits: prompt.quitKey != nil) { [shared] n, _ in
            // "Quit, and don't ask again" is the third.
            guard n == 0 || n == 2 else { return }
            if n == 2 { shared.store.settings.warnBeforeQuitting = false }
            shared.tellEngine("quit")
        }
    }
}
