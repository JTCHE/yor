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
        /// Its picture is its file's: a number that changes with the file.
        var stamp: Int?
        var menu: [[DesktopDownloads.MenuItem]]
    }
    /// The running downloads' progress together; nil when none runs.
    var progress: Double?
    /// The list, oldest first, while it is open.
    var rows: [Row]?
    /// One that just started, thrown from (`x`, `y`) in the window at the Library button (DownloadFlight); `n` is new each time.
    var flight: Flight?
    /// The card of a file just renamed (DownloadRenameCard).
    var renamed: Card?

    struct Flight: Encodable, Equatable {
        var n: Int
        var x: Double
        var y: Double
    }
    /// The file standing on the Library button, or the badge in its place while it runs; `row`: its own in the list.
    struct Bin: Encodable, Equatable {
        var n: Int
        var name: String
        var running: Bool
        var row: String?
    }
    struct Card: Encodable, Equatable {
        var n: Int
        var old: String
        var new: String
    }
}

/// What a window shows of the downloads for a moment.
struct DownloadsMoment {
    var flight: DownloadsState.Flight?
    var renamed: (n: Int, files: DesktopDownloads.Renamed)?
    /// One was asked for in this window, not told of yet.
    var starts = false
    var turn = 0
    mutating func next() -> Int {
        turn += 1
        return turn
    }
}

extension Shared {
    /// Before each telling: the files the engine may draw small for the lists that are open.
    func settleDownloadPictures() {
        var files: [String] = []
        for shell in windows.values where shell.downloadsNow != nil {
            files += DesktopDownloads.pictures(shell.downloads.listed(fileExists: Shell.onDisk)).filter { FilesOnDisk.shared.state($0) == .here && !files.contains($0) }
        }
        for shell in windows.values where shell.library.page == .downloads { files += shell.libraryPictures.map(\.path).filter { !files.contains($0) } }
        files.sort()
        guard files != downloadPicturesTold, let list = try? encoder.encode(files) else { return }
        downloadPicturesTold = files
        tellEngine("mediaFiles", text: String(decoding: list, as: UTF8.self))
    }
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
        }, flight: downloadsMoment.flight, renamed: downloadsMoment.renamed.map { .init(n: $0.n, old: Self.name(of: $0.files.from), new: Self.name(of: $0.files.to)) })
    }

    func downloadRow(_ row: DownloadList.Listed, now: Date) -> DownloadsState.Row {
        var it = DownloadsState.Row(id: row.id, name: row.name, line: downloads.line(row, now: now), picture: "file",
                                    menu: downloads.menu(for: row, windows: Self.windows, fileExists: Self.onDisk))
        switch row {
        case .finished(let e):
            it.path = e.path
            if FilesOnDisk.shared.state(e.path) == .away { it.cloud = true } else if DownloadMenu.Kind.named(e.name) == .image { it.stamp = Int(e.date.timeIntervalSince1970) }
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
            let now = Date(), known = downloads.live.contains { $0.id == report.id }, ran = downloads.live.contains { $0.id == report.id && $0.running }
            if downloads.report(report, now: now) { saveDownloads() }
            for shell in shared.windows.values where shell.incognito == incognito { shell.downloadBin?.heard(report, ran: ran, now: now) }
            if !known, report.state != .dangerous, let live = downloads.live.first(where: { $0.id == report.id }) { stand(live, now: now) }
            shared.agentsHear(download: report.id, state: command.state ?? "", first: !known, from: command.id)
            // Of a Little Window's page: its card there.
            if let page = command.id, let shell = shared.littles.first(where: { $0.littlePage?.id == page }) {
                let running = downloads.live.contains { $0.id == report.id && $0.running }
                shell.little?.downloads(report.id, running: running)
            }
        case .downloadRemoved:
            guard let n = command.n else { return false }
            downloads.removed(UInt32(truncatingIfNeeded: n))
            for shell in shared.windows.values where shell.downloadBin?.id == UInt32(truncatingIfNeeded: n) && shell.downloadBin?.finished == false { shell.downloadBin = nil }
            shared.agentsHear(download: UInt32(truncatingIfNeeded: n), state: "removed", first: false, from: nil)
        case .downloadStarted:
            guard let x = command.x, let y = command.y, little == nil else { return false }
            let n = downloadsMoment.next()
            downloadsMoment.flight = .init(n: n, x: x, y: y)
            downloadsMoment.starts = true
            // Long landed: a sidebar shown later throws nothing.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                if self?.downloadsMoment.flight?.n == n { self?.downloadsMoment.flight = nil }
            }
        case .downloadRenamed:
            guard let shown = downloadsMoment.renamed, command.n == shown.n else { return false }
            downloadsMoment.renamed = nil
            switch command.title {
            case "undo": rename(.init(from: shown.files.to, to: shown.files.from), tells: false)
            case "open": open(file: shown.files.to)
            case "close": break
            default: return false
            }
        case .downloadsOpen:
            guard let on = command.on else { return false }
            guard on != (downloadsNow != nil) else { return true }
            // Seen in the list, one that ended doesn't come back to the button.
            if !on, let bin = downloadBin, !bin.returns(downloads.live), downloads.listed(fileExists: Self.onDisk).contains(where: bin.isRow) { downloadBin = nil }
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

    var downloadBinState: DownloadsState.Bin? {
        downloadBin.map { bin in
            .init(n: Int(bin.id), name: bin.name, running: bin.running(downloads.live),
                  row: downloadsNow == nil ? nil : downloads.listed(fileExists: Self.onDisk).first(where: bin.isRow)?.id)
        }
    }

    /// On the Library button of the window it was asked in, until its time is up.
    private func stand(_ download: DownloadList.Live, now: Date) {
        let shell = shared.windows.values.first { $0.downloadsMoment.starts && $0.incognito == incognito } ?? self
        shell.downloadsMoment.starts = false
        guard shell.little == nil else { return }
        shell.downloadBin = DesktopDownloadBin(download, now: now)
        shell.downloadBinWait?.cancel()
        shell.downloadBinWait = Task { @MainActor [weak shell] in
            while let shell, let bin = shell.downloadBin {
                let wait = bin.leaves(live: shell.downloads.live, now: Date())
                if wait == 0 { shell.downloadBin = nil; return }
                do { try await Task.sleep(for: .seconds(wait ?? 5)) } catch { return }
            }
        }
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
        guard !readsDownloads else {
            readsDownloadsAgain = true
            return
        }
        readsDownloads = true
        let hidden = Set(store.settings.mediaHidden), shows = ScreenshotFeed.enabled(store.settings)
        Task { @MainActor [weak self] in
            let (files, shots, states) = await Task.detached(priority: .userInitiated) {
                let folder = DownloadsFolder.current.path
                var newest = DownloadsFolderFeed.Newest(hidden: hidden), states: [String: FolderFiles.OnDisk] = [:]
                FolderFiles.each(in: folder) { file in
                    guard file.kind != .link else { return }
                    newest.add(.init(path: folder + "/" + file.name, date: file.date))
                    if file.onDisk == .away { states[folder + "/" + file.name] = .away }
                }
                var shots: [ScreenshotFeed.Shot] = []
                if shows, let folder = MediaScanner.url(.screenshots)?.path {
                    let since = Date() - ScreenshotFeed.window
                    FolderFiles.each(in: folder) { file in
                        guard file.kind == .file, file.date >= since else { return }
                        shots.append(.init(path: folder + "/" + file.name, date: file.date))
                        if file.onDisk == .away { states[folder + "/" + file.name] = .away }
                    }
                    shots = Array(shots.sorted { $0.date > $1.date }.prefix(ScreenshotFeed.readLimit))
                }
                return (newest.files, shots, Dictionary((newest.files.map(\.path) + shots.map(\.path)).map { ($0, states[$0] ?? .here) }) { a, _ in a })
            }.value
            guard let self else { return }
            self.readsDownloads = false
            FilesOnDisk.shared.learn(states)
            // Hidden from Cra while the folder was read.
            let hidden = Set(self.store.settings.mediaHidden)
            self.downloads.folder = DownloadsFolderFeed.entries(files.filter { !hidden.contains($0.path) })
            self.downloads.screenshots = ScreenshotFeed.entries(shots, enabled: ScreenshotFeed.enabled(self.store.settings), hidden: hidden,
                                                                downloads: self.downloads.entries, now: Date())
            // Opened again meanwhile: what came since, or Media turned on.
            if self.readsDownloadsAgain {
                self.readsDownloadsAgain = false
                self.readDownloadsFolder()
            }
        }
    }

    private static func name(of path: String) -> String { (path as NSString).lastPathComponent }

    /// Renames the file, its rows with it; `tells`: and shows the card.
    private func rename(_ files: DesktopDownloads.Renamed, tells: Bool = true) {
        let fm = FileManager.default, new = Self.name(of: files.to)
        // Another file there stays; the same one may only change its letters' case.
        if fm.fileExists(atPath: files.to), files.from.lowercased() != files.to.lowercased() || !Self.windows {
            return toast(L10n.tr("“\(new)” already exists"))
        }
        do { try fm.moveItem(atPath: files.from, toPath: files.to) } catch { return toast(L10n.tr("Couldn’t Rename “\(Self.name(of: files.from))”")) }
        FilesOnDisk.shared.learn([files.from: .gone, files.to: .here])
        downloads.renamed(files)
        for shell in shared.windows.values { shell.downloadBin?.renamed(files) }
        saveDownloads()
        if tells { downloadsMoment.renamed = (downloadsMoment.next(), files) }
    }

    func act(_ action: String, on row: DownloadList.Listed) -> Bool {
        switch (row, action) {
        case (.finished(let e), "open"): open(file: e.path)
        case (.finished(let e), "copy"): order("copyFile", text: e.path)
        case (.finished(let e), "showInFinder"): order("showFile", text: e.path)
        case (.live(let l), "showInFinder"): order("showFile", text: l.path)
        case (.live(let l), "pause"), (.live(let l), "resume"), (.live(let l), "cancel"), (.live(let l), "keep"):
            order(action + "Download", n: Int(l.id))
        case (_, "hide"): hide(row)
        case (.finished(let e), "drag"): order("dragFile", text: e.path)
        case (.finished(let e), "rename"):
            ask(.renameFile(e.name)) { [weak self] n, typed in
                guard n == 0, let name = DesktopDownloads.newName(typed, for: e.name) else { return }
                let folder = (e.path as NSString).deletingLastPathComponent
                self?.rename(.init(from: e.path, to: folder + (folder.hasSuffix("/") ? "" : "/") + name))
            }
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
        for shell in shared.windows.values where shell.downloadBin?.isRow(row) == true { shell.downloadBin = nil }
        if let path = downloads.hide(row, downloadsFolder: DownloadsFolder.current.path), !store.settings.mediaHidden.contains(path) {
            store.settings.mediaHidden.append(path)
        }
        saveDownloads()
    }
}
