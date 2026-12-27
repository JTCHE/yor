import AppKit
import CraCore
import Foundation

/// Settings ▸ Sync (UI/Settings/SyncSection.swift): the Mac's own sync service, on a folder Dropbox, Syncthing or the like
/// keeps the same on every computer.
extension Shared {
    /// AppDelegate's, once the store is loaded.
    func startSync() {
        sync.keybindingsChanged = { [weak self] in self?.bindings.reloadOverrides() }
        sync.start()
    }

    /// From the windows: the service looks in its folder as Cra comes forward, and seldom behind other apps. Going from one of
    /// Cra's windows to another isn't leaving.
    func became(active: Bool) {
        leaving?.cancel()
        leaving = nil
        guard !active else {
            if !inFront { inFront = true }
            updates.behindSince = nil
            let app = NSApplication.shared, came = !app.isActive
            app.isActive = true
            store.appInUse = true
            if came { NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil) }
            NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: nil)
            return sync.appBecame(active: true)
        }
        leaving = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            NSApplication.shared.isActive = false
            self?.store.appInUse = false
            self?.inFront = false
            self?.updates.behindSince = Date()
            NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: nil)
            self?.sync.appBecame(active: false)
        }
    }
}

extension Shell {
    var syncState: DesktopSync {
        let sync = shared.sync
        var state = DesktopSync(error: sync.error, asks: sync.pendingChoice != nil, arriving: sync.awaitingDownload, lastSync: sync.lastSync,
                                otherDevices: sync.otherDevices, transferring: sync.transferring, notice: syncNotice)
        if case .folder(let path)? = sync.location { state.folder = path }
        return state
    }

    /// The Mac's alert stands over Sync until it is answered, a relaunch later too.
    func settleSync() {
        guard settingsPage == .sync, asking == nil, let found = shared.sync.pendingChoice else { return }
        ask(.useOtherSidebar(found)) { [weak self] n, _ in
            guard let sync = self?.shared.sync, sync.pendingChoice != nil else { return }
            switch n {
            case 0: sync.useRemote()
            case 1: sync.useLocal()
            default: sync.disable()
            }
        }
    }

    /// The sidebar that couldn't be read is back: whether that is what the person wants, over the first window with tabs.
    func settleRecovery() {
        guard shared.sidebarRestored, asking == nil, !incognito else { return }
        shared.sidebarRestored = false
        ask(.restoredSidebar) { [store] n, _ in if DesktopSidebarRecovery.startsFresh(answer: n) { store.replace(document: .fresh()) } }
    }

    func pick(_ what: DesktopSync.Pick) { shared.order("pickFolder", text: what.title, title: what.rawValue, in: window) }

    /// From the engine: the folder picked for `title`.
    func picked(_ command: ShellCommand) -> Bool {
        if let profile = command.title?.split(separator: " "), profile.count == 2, profile[0] == "downloads" { return picked(downloads: command.path, for: String(profile[1])) }
        guard let what = command.title.flatMap(DesktopSync.Pick.init), let path = command.path, HostPath.isAbsolute(path) else { return false }
        let url = URL(fileURLWithPath: path, isDirectory: true), sync = shared.sync
        syncNotice = nil
        switch what {
        case .sync: if case .failed(let reason) = sync.enable(folder: url) { syncNotice = reason }
        case .export:
            sync.export(to: url) { [weak self] failed in
                let shown = DesktopSync.shown(path)
                self?.syncNotice = failed.map { L10n.tr("Not exported: \($0)") } ?? L10n.tr("Exported to \(shown)/Cra.")
            }
        case .import:
            sync.summary(ofBundleIn: url) { [weak self] found in
                guard let self else { return }
                guard let found else { return self.syncNotice = L10n.tr("The folder holds no Cra settings.") }
                self.ask(.importSettings(found)) { [weak self] n, _ in
                    guard n == 0 else { return }
                    sync.importBundle(from: url) { [weak self] failed in self?.syncNotice = failed ?? L10n.tr("Settings imported.") }
                }
            }
        }
        return true
    }
}
