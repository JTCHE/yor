import CraCore
import CraEngine
import Foundation
import Unlock

// A space locked on a Mac and synced here (AppDelegate+SpaceLock, SpaceLockPrompt): its name stays in sight, its tabs come back once the
// system has the person's password. When it locks again is the store's (SpaceLockSession). Making a lock is still the Mac's.

extension Shared {
    func startSpaceLocks() {
        store.onLocksChanged = { [weak self] in self?.locksChanged($0) }
        watchForSleep()
    }

    /// `locked`: the spaces that locked just now, none when one opened.
    private func locksChanged(_ locked: Set<UUID>) {
        for shell in littles { shell.within { shell.hideWithSpace() } }
        // Their pages have the sound their tabs say again; what was paused stays paused.
        for id in mutedForLock where !behindLock(id) {
            mutedForLock.remove(id)
            if store.item(id)?.tab?.muted != true { tellEngine("unmutePage", id: id) }
        }
        guard !locked.isEmpty else { return }
        for shell in browsers.values { shell.within { shell.hideLockedTabs() } }
        for id in pages.keys where store.isLocked(item: id) && !sleep.isAsleep(id) {
            if pictures.inside == id { tellEngine("pictureExit", id: id) }
            if audible.contains(id) || player.entry(id) != nil { quietForLock(id) }
        }
    }

    /// A tab's page, or that of a Little Window which went with its space.
    func behindLock(_ page: UUID) -> Bool { store.isLocked(item: page) || littles.contains { $0.littleHidden && $0.littlePage?.id == page } }

    /// BrowserManager.quietForLock: a page behind a lock is paused and has no sound until its space opens. A call goes on, and is quiet
    /// once it ends.
    func quietForLock(_ id: UUID) {
        guard behindLock(id), !capturing.contains(id) else { return }
        if audible.contains(id) || player.entry(id) != nil { play(id, "pause") }
        if mutedForLock.insert(id).inserted { tellEngine("mutePage", id: id) }
    }

    /// The Mac hears of its sleep. Here the clock that stops meanwhile is compared with the one that doesn't: the first look after it
    /// locks what is open.
    private func watchForSleep() {
        let running = SuspendingClock.now, all = ContinuousClock.now
        var before = Duration.zero
        Task { @MainActor [weak self] in
            while true {
                // Often only while a locked space is open.
                let open = self.map { shared in shared.store.orderedSpaces.contains { shared.store.lockState(space: $0.id) == .open } } ?? false
                try? await Task.sleep(for: .seconds(open ? 5 : 60))
                guard let self, Shared.running === self else { return }
                let behind = all.duration(to: .now) - running.duration(to: .now)
                if DesktopUnlock.slept(behind: behind, before: before) { store.lockAllSpaces() }
                before = behind
            }
        }
    }

    // MARK: Opening

    /// `then` once the space is open, at once when it isn't locked.
    func unlock(space id: UUID, over shell: Shell, then: @escaping @MainActor () -> Void = {}) {
        guard let space = store.space(id) else { return }
        guard store.isLocked(space: id) else { return then() }
        askWhoItIs(L10n.tr("Type your password to show the tabs in “\(space.title)”."), space: space, over: shell) { [weak self] in
            self?.store.unlock(space: id)
            then()
        }
    }

    /// Remove Space Lock on a locked space asks first.
    func removeLock(ofSpace id: UUID, over shell: Shell) {
        guard let space = store.space(id) else { return }
        guard store.isLocked(space: id) else { return store.setLocked(false, forSpace: id) }
        askWhoItIs(L10n.tr("Type your password to remove the lock from “\(space.title)”."), space: space, over: shell) { [weak self] in self?.store.setLocked(false, forSpace: id) }
    }

    private func askWhoItIs(_ message: String, space: Space, over shell: Shell, opened: @escaping @MainActor () -> Void) {
        // A second press doesn't stack another window.
        guard !asksPassword else { return }
        asksPassword = true
        let answered = { @MainActor [weak self, weak shell] (answer: DesktopUnlock.Answer) in
            guard let self else { return }
            asksPassword = false
            switch answer {
            case .opened: opened()
            case .refused: break
            case .cannotAsk: _ = shell?.ask(.cannotUnlock(space.title)) { _, _ in }
            }
            publish()
        }
        #if DEBUG
        if let answer = DesktopUnlock.testAnswer(ProcessInfo.processInfo.environment) { return answered(answer) }
        #endif
        // A thread of its own: it waits for as long as the person takes.
        Thread.detachNewThread {
            let answer = Self.systemAsks(message)
            DispatchQueue.main.async { MainActor.assumeIsolated { answered(answer) } }
        }
    }

    nonisolated private static func systemAsks(_ message: String) -> DesktopUnlock.Answer {
        #if os(Windows)
        let title = Array("Yor".utf16) + [0], text = Array(message.utf16) + [0]
        return switch Int(cra_unlock_ask(title, text)) { case CRA_UNLOCK_OPENED: .opened; case CRA_UNLOCK_REFUSED: .refused; default: .cannotAsk }
        #else
        if let start = (try? String(contentsOfFile: "/proc/self/stat", encoding: .utf8)).flatMap(DesktopUnlock.startTime),
           let ended = run("/usr/bin/pkcheck", DesktopUnlock.pkcheck(process: getpid(), start: start, user: getuid())),
           let answer = DesktopUnlock.pkcheck(ended: ended) { return answer }
        return run("/usr/bin/pkexec", DesktopUnlock.pkexec).map(DesktopUnlock.pkexec(ended:)) ?? .cannotAsk
        #endif
    }

    #if !os(Windows)
    /// How it ended; nil when it isn't there. A signal is no yes.
    nonisolated private static func run(_ program: String, _ arguments: [String]) -> Int32? {
        let run = Process()
        run.executableURL = URL(fileURLWithPath: program)
        run.arguments = arguments
        run.currentDirectoryURL = URL(fileURLWithPath: "/")
        (run.standardInput, run.standardOutput, run.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice, FileHandle.nullDevice)
        guard (try? run.run()) != nil else { return nil }
        run.waitUntilExit()
        return run.terminationReason == .exit ? run.terminationStatus : -1
    }
    #endif
}

extension Shell {
    /// A locked space as the interface has it: its name, icon and colours.
    func veiled(_ row: ShellState.SpaceRow) -> ShellState.SpaceRow {
        guard store.isLocked(space: row.id) else { return row }
        var row = row
        row.locked = true
        (row.selectedTab, row.lent, row.favoritesCard, row.tidy, row.liveFolders, row.places) = (nil, nil, nil, nil, nil, [])
        (row.favorites, row.pinned, row.today) = ([], [], [])
        return row
    }

    /// The pages behind a lock, which the engine keeps as it does a Peek's: they are as they were once it opens.
    var lockedPages: [PeekPage] {
        guard !store.lockedSpaces.isEmpty else { return [] }
        return shared.pages.keys.filter { store.isLocked(item: $0) && (shared.holders[$0] ?? store.lastNormalWindowID) == window }.sorted { $0.uuidString < $1.uuidString }
            .compactMap { id in store.item(id)?.tab.map { PeekPage(id: id, url: $0.url, profile: profileFolder(of: id)) } }
    }

    /// MainWindowController.hideLockedTabs: what else of them is on screen goes with them.
    func hideLockedTabs() {
        switcher = nil
        if commandBar.isOpen { commandBar.close() }
        guard store.isLocked(space: store.focusedSpaceID) else { return }
        toastText = nil
        keyRing = nil
        // What a page of the space asked goes unanswered, as Escape would leave it.
        if asking != nil { answer(nil) }
    }

    /// AppDelegate.perform's guard: whether the command `id` is left for when the space in front is open. One that opens a page asks for
    /// the password, and runs then.
    func waitsForUnlock(_ id: String, held: Int) -> Bool {
        let space = store.focusedSpaceID
        guard store.isLocked(space: space) else { return false }
        switch DesktopUnlock.command(id, liveFolder: LiveFolderPluginStore.shared.entry(forCommand: id) != nil, hasMeeting: LiveCalendarClient.shared.nextCall()?.meetingURL != nil) {
        case .runs: return false
        case .waits: return true
        case .asks:
            opens(in: space) { [weak self] in self?.perform(id, held: held) }
            return true
        }
    }

    /// `open` puts something in `space`: at once, or once the password has opened it. Refused, nothing opens.
    func opens(in space: UUID, _ open: @escaping @MainActor () -> Void) {
        guard store.isLocked(space: space) else { return open() }
        shared.unlock(space: space, over: self) { [weak self] in self?.within(open) }
    }

    /// LittleWindowController.hideWithSpace: a Little Window opened from a locked space goes with its tabs, and is back with its page as
    /// it was. The engine has no order that hides a window: it is minimized, and says that the space is locked wherever that does
    /// nothing. On Wayland it only says so: a window can't come back from there by itself.
    func hideWithSpace() {
        let hides = store.isLocked(space: littleOrigin)
        guard hides != littleHidden else { return }
        littleHidden = hides
        guard hides else {
            guard shared.windowsFloat else { return }
            order("activateWindow")
            return shared.order("activateWindow", in: store.lastNormalWindowID)
        }
        little?.closeMenus()
        if commandBar.isOpen { commandBar.close() }
        toastText = nil
        if asking != nil { answer(nil) }
        if let page = littlePage {
            if shared.pictures.inside == page.id { shared.tellEngine("pictureExit", id: page.id) }
            shared.quietForLock(page.id)
        }
        if shared.windowsFloat { order("minimizeWindow") }
    }

    /// What such a window says: its page stays the engine's to keep, and nothing of it is shown.
    func hiddenState(of little: LittleState, space: Space) -> ShellState {
        let space = littleOrigin.flatMap(store.space) ?? space
        return ShellState(window: window, incognito: false, standalone: true, elsewhere: [], focusedSpace: space.id, spaces: [
            .init(id: space.id, title: space.title, emoji: space.emoji, symbol: space.symbol, image: Self.picture(space.iconImage), tinted: space.tintsIconImage ? true : nil,
                  palette: DesktopPalette(theme: space.theme, systemDark: systemDark, forcedDark: forcedDark, incognito: false),
                  favoritesList: space.favoritesContainerID, pinnedList: space.pinnedContainerID, todayList: space.todayContainerID, favorites: [], pinned: [], today: [], locked: true),
        ], sidebar: false, sidebarWidth: 0, tracks: false, reveals: 0, makingSpace: false, forcedDark: forcedDark, downloads: .init(), peeks: littlePages, little: little, pops: 0,
                   back: false, forward: false, loading: false, icons: shared.icons.turns)
    }

    /// Something was opened behind the lock of the space in front: the person is asked, and then sees it. What was in there when it
    /// locked, or when Yor started, asks nothing.
    func settleLock() {
        let locked = store.lockedSpaces, selected = store.window(window).selectedTabPerSpace
        guard !locked.isEmpty else { return lockedTabs = [:] }
        let before = lockedTabs, space = store.focusedSpaceID
        lockedTabs = Dictionary(uniqueKeysWithValues: locked.map { ($0, selected[$0]) })
        guard let was = before[space], let tab = selected[space], tab != was, let item = store.item(tab),
              DesktopUnlock.asksFor(opened: item.createdAt, empty: item.isEmptyTab, now: Date()) else { return }
        Task { @MainActor [weak self] in if let self { shared.unlock(space: space, over: self) } }
    }
}
