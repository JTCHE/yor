import CraCore
import Foundation

/// The list over the Library button (UI/Sidebar/DownloadsTray.swift), and the badge on it.
struct DownloadsState: Encodable, Equatable {
    struct Row: Encodable, Equatable {
        var id: String
        var name: String
        /// How far it got, or how long ago it landed.
        var line: String
        var picture: String
        var progress: Double?
        var path: String?
        /// Not to be opened for its icon (FilesOnDisk).
        var cloud: Bool?
        var menu: [[DesktopDownloads.MenuItem]]
    }
    /// The running downloads' progress together; nil when none runs.
    var progress: Double?
    /// The list, oldest first, while it is open.
    var rows: [Row]?
}

extension Shell {
    static let onDisk: (String) -> Bool = { path in MainActor.assumeIsolated { FilesOnDisk.shared.exists(path) } }
    #if os(Windows)
    private static let windows = true
    #else
    private static let windows = false
    #endif

    var downloadsState: DownloadsState {
        let now = downloadsNow
        return .init(progress: downloads.progress, rows: now.map { now in
            downloads.listed(fileExists: Self.onDisk).map { downloadRow($0, now: now) }
        })
    }

    func downloadRow(_ row: DownloadList.Listed, now: Date) -> DownloadsState.Row {
        var it = DownloadsState.Row(id: row.id, name: row.name, line: downloads.line(row, now: now), picture: "file",
                                    menu: downloads.menu(for: row, windows: Self.windows, fileExists: Self.onDisk))
        switch row {
        case .finished(let e):
            it.path = e.path
            if FilesOnDisk.shared.state(e.path) == .away { it.cloud = true }
        case .live(let l):
            it.picture = "\(DownloadsTrayRow.picture(finished: false, running: l.running))"
            if l.running { it.progress = DownloadList.progress([l]) }
        }
        return it
    }

    func run(downloads command: ShellCommand) -> Bool {
        switch command.do {
        case .download:
            guard let n = command.n, let state = command.state.flatMap(DesktopDownloads.Report.State.init), let name = command.title else { return false }
            let report = DesktopDownloads.Report(id: UInt32(truncatingIfNeeded: n), state: state, name: name, path: command.path ?? "", url: command.url ?? "",
                                                 received: Int64(command.x ?? 0), total: Int64(command.y ?? 0))
            if state == .complete, !report.path.isEmpty { FilesOnDisk.shared.learn([report.path: .here]) }
            if downloads.report(report, now: Date()) { saveDownloads() }
            // Of a Little Window's page: its card there.
            if let page = command.id, let shell = shared.littles.first(where: { $0.littlePage?.id == page }) {
                let running = downloads.live.contains { $0.id == report.id && $0.running }
                shell.little?.downloads(report.id, running: running)
            }
        case .downloadRemoved:
            guard let n = command.n else { return false }
            downloads.removed(UInt32(truncatingIfNeeded: n))
        case .downloadsOpen:
            guard let on = command.on else { return false }
            guard on != (downloadsNow != nil) else { return true }
            downloadsNow = on ? Date() : nil
            if on {
                FilesOnDisk.shared.refresh()
                readDownloadsFolder()
                tickDownloads()
            }
        case .downloadAct:
            guard let id = command.url, let action = command.title, let row = (downloads.listed(fileExists: Self.onDisk) + libraryDownloads).first(where: { $0.id == id }) else { return false }
            return act(action, on: row)
        default: return false
        }
        return true
    }

    /// The ages tick while the list is up.
    private func tickDownloads() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self, self.downloadsNow != nil else { return }
            self.downloadsNow = Date()
            FilesOnDisk.shared.refresh()
            self.tickDownloads()
        }
    }

    /// Read as the list opens, not at the start (DownloadsFolderWatcher), and off the main thread as there: thousands of
    /// files, or a cloud's, take their time. The list has Cra's own downloads meanwhile.
    private func readDownloadsFolder() {
        guard !readsDownloads else { return }
        readsDownloads = true
        let hidden = Set(store.settings.mediaHidden)
        Task { @MainActor [weak self] in
            let (files, states) = await Task.detached(priority: .userInitiated) {
                let folder = DownloadsFolder.current.path
                var newest = DownloadsFolderFeed.Newest(hidden: hidden), states: [String: FolderFiles.OnDisk] = [:]
                FolderFiles.each(in: folder) { file in
                    guard file.kind != .link else { return }
                    newest.add(.init(path: folder + "/" + file.name, date: file.date))
                    if file.onDisk == .away { states[folder + "/" + file.name] = .away }
                }
                return (newest.files, Dictionary(uniqueKeysWithValues: newest.files.map { ($0.path, states[$0.path] ?? .here) }))
            }.value
            guard let self else { return }
            self.readsDownloads = false
            FilesOnDisk.shared.learn(states)
            // Hidden from Cra while the folder was read.
            self.downloads.folder = DownloadsFolderFeed.entries(files.filter { !self.store.settings.mediaHidden.contains($0.path) })
        }
    }

    private func act(_ action: String, on row: DownloadList.Listed) -> Bool {
        switch (row, action) {
        case (.finished(let e), "open"): open(file: e.path)
        case (.finished(let e), "copy"): order("copyFile", text: e.path)
        case (.finished(let e), "showInFinder"): order("showFile", text: e.path)
        case (.live(let l), "showInFinder"): order("showFile", text: l.path)
        case (.live(let l), "pause"), (.live(let l), "resume"), (.live(let l), "cancel"), (.live(let l), "keep"):
            order(action + "Download", n: Int(l.id))
        case (_, "hide"): hide(row)
        case (.finished(let e), "moveToTrash"):
            #if os(Windows)
            order("recycleFile", text: e.path)
            #else
            let home = ProcessInfo.processInfo.environment["XDG_DATA_HOME"].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? NSHomeDirectory() + "/.local/share"
            do { try XDGTrash.move(e.path, dataHome: home) } catch {
                toast(L10n.tr("Couldn’t Move “\(e.name)” to Trash"))
                return true
            }
            #endif
            _ = downloads.hide(row, downloadsFolder: "")
            saveDownloads()
        default: return false
        }
        return true
    }

    private func open(file path: String) {
        switch DesktopDownloads.opening(path) {
        case .system: order("openFile", text: path)
        case .tab(let address):
            leaveLibrary()
            store.createTab(url: address)
        case .link:
            Task { @MainActor [weak self] in
                let address = await Task.detached { (try? Data(contentsOf: URL(fileURLWithPath: path))).flatMap(DesktopDownloads.address(inLink:)) }.value
                guard let self else { return }
                guard let address else { return self.order("openFile", text: path) }
                self.leaveLibrary()
                self.store.createTab(url: address)
            }
        }
    }

    private func saveDownloads() {
        if !incognito { shared.downloadsFile.save(DownloadList.saved(downloads.entries)) }
    }

    private func hide(_ row: DownloadList.Listed) {
        if let path = downloads.hide(row, downloadsFolder: DownloadsFolder.current.path), !store.settings.mediaHidden.contains(path) {
            store.settings.mediaHidden.append(path)
        }
        saveDownloads()
    }
}
