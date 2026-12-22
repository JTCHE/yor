import Foundation

/// The downloads on Windows and Linux, as DownloadHistory and the hover list keep them on the Mac: what the engine reports,
/// and the rows the list over the Library button draws.
public struct DesktopDownloads: Sendable {
    /// The engine's word on one download.
    public struct Report: Equatable, Sendable {
        public enum State: String, Sendable {
            case running, paused, complete, cancelled, failed
            /// Chrome holds a file of a risky kind until someone keeps it.
            case dangerous
        }
        public var id: UInt32
        public var state: State
        public var name: String
        public var path: String
        public var url: String
        public var received: Int64
        public var total: Int64
        public init(id: UInt32, state: State, name: String, path: String, url: String = "", received: Int64 = 0, total: Int64 = 0) {
            self.id = id
            self.state = state
            self.name = name
            self.path = path
            self.url = url
            self.received = received
            self.total = total
        }
    }

    /// Finished ones, as downloads.json keeps them, newest last.
    public private(set) var entries: [DownloadList.Entry]
    public private(set) var live: [DownloadList.Live] = []
    /// Those Chrome holds back.
    public private(set) var held: Set<UInt32> = []
    /// What else is in the Downloads folder (DownloadsFolderFeed).
    public var folder: [DownloadList.Entry] = []
    /// The last day's screenshots (ScreenshotFeed), from their folder: neither system marks the files.
    public var screenshots: [DownloadList.Entry] = []

    /// Where this session's came from, by path (the Mac reads it off the file).
    public private(set) var origins: [String: String] = [:]

    public init(entries: [DownloadList.Entry] = []) { self.entries = entries }

    /// Library ▸ Downloads.
    public func library(query: String, fileExists: (String) -> Bool) -> [DownloadList.Listed] {
        DownloadList.library(entries: entries, live: live, query: query, fileExists: fileExists)
    }

    /// The line under a name there: a finished file's kind and site.
    public func libraryLine(_ row: DownloadList.Listed, now: Date) -> String {
        guard case .finished(let e) = row else { return line(row, now: now) }
        return DesktopLanguage.origin(DownloadRow.libraryDetail(kind: DownloadMenu.Kind.named(e.name), whereFroms: origins[e.path].map { [$0] } ?? []))
    }

    /// True when `entries` changed, and with them downloads.json.
    public mutating func report(_ r: Report, now: Date) -> Bool {
        held.remove(r.id)
        if r.state == .dangerous { held.insert(r.id) }
        guard r.state == .complete else {
            let old = live.first { $0.id == r.id }
            let new = DownloadList.Live.reported(old, id: r.id, name: r.name, path: r.path, received: r.received, total: r.total,
                                                 percent: r.total > 0 ? Int(r.received * 100 / r.total) : 0, cancelled: r.state == .cancelled,
                                                 failed: r.state == .failed, paused: r.state == .paused, url: r.url, now: now)
            if let i = live.firstIndex(where: { $0.id == r.id }) { live[i] = new } else { live.append(new) }
            return false
        }
        live.removeAll { $0.id == r.id }
        guard !r.path.isEmpty else { return false }
        entries.append(.init(id: UUID(), path: r.path, date: now))
        if !r.url.isEmpty { origins[r.path] = r.url }
        if entries.count > 200 { entries.removeFirst(entries.count - 200) }
        return true
    }

    /// Chrome dropped it from its own list (DownloadList.removedByChrome).
    public mutating func removed(_ id: UInt32) {
        live = DownloadList.removedByChrome(id, from: live)
        held.remove(id)
    }

    public var progress: Double? { DownloadList.progress(live) }

    public func listed(fileExists: (String) -> Bool) -> [DownloadList.Listed] {
        DownloadList.tray(entries: entries, live: live, screenshots: screenshots, folder: folder, limit: DownloadsTrayPlacement.rows, fileExists: fileExists)
    }

    /// Takes a row off the list; a file's path when it must stay off the folder's rows too.
    public mutating func hide(_ row: DownloadList.Listed, downloadsFolder: String) -> String? {
        switch row {
        case .live(let l):
            removed(l.id)
            return nil
        case .finished(let e):
            entries.removeAll { $0.id == e.id }
            folder.removeAll { $0.path == e.path }
            let shot = screenshots.contains { $0.path == e.path }
            screenshots.removeAll { $0.path == e.path }
            return shot || DownloadsFolderFeed.isTopLevel(e.path, of: downloadsFolder) ? e.path : nil
        }
    }

    /// The name a file takes from what was typed in place of `name`'s, which keeps its ending; nil when nothing changes.
    /// What no name may hold becomes a dash, as in Finder.
    public static func newName(_ typed: String, for name: String, windows: Bool = HostPath.isWindows) -> String? {
        let ending = (name as NSString).pathExtension
        var stem = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        // Typed again at its end, it isn't doubled.
        if !ending.isEmpty, stem.lowercased().hasSuffix("." + ending.lowercased()) { stem = String(stem.dropLast(ending.count + 1)) }
        stem = String(stem.unicodeScalars.map { $0.value < 32 || (windows ? "<>:\"/\\|?*" : "/").unicodeScalars.contains($0) ? "-" : Character($0) })
        while windows, ending.isEmpty, stem.hasSuffix(".") || stem.hasSuffix(" ") { stem.removeLast() }
        guard !stem.isEmpty, stem != ".", stem != ".." else { return nil }
        let new = ending.isEmpty ? stem : stem + "." + ending
        return new == name ? nil : new
    }

    /// A file renamed from its row: the card that says so, with the way back (DownloadRenameCard).
    public struct Renamed: Equatable, Sendable {
        public var from: String
        public var to: String
        public init(from: String, to: String) { (self.from, self.to) = (from, to) }
    }

    /// The file at `r.from` is at `r.to` now: its rows and where it came from go along.
    public mutating func renamed(_ r: Renamed) {
        func moved(_ list: inout [DownloadList.Entry]) { for i in list.indices where list[i].path == r.from { list[i].path = r.to } }
        moved(&entries)
        moved(&folder)
        moved(&screenshots)
        origins[r.to] = origins.removeValue(forKey: r.from)
    }

    /// The files whose picture their row shows, as the Mac's 40 px thumbnails.
    public static func pictures(_ rows: [DownloadList.Listed]) -> [String] {
        rows.compactMap { row in
            guard case .finished(let e) = row, DownloadMenu.Kind.named(e.name) == .image else { return nil }
            return e.path
        }
    }

    /// A row's menu: the Mac's groups. A held download is kept or cancelled.
    public func menu(for row: DownloadList.Listed, windows: Bool, fileExists: (String) -> Bool) -> [[MenuItem]] {
        if case .live(let l) = row, held.contains(l.id) {
            return [[.init(action: "keep", title: L10n.tr("Keep File")), .init(action: "cancel", title: L10n.tr("Cancel Download"))]]
        }
        return DownloadMenu.sections(for: row, fileExists: fileExists).map { group in
            group.flatMap { action -> [MenuItem] in
                let title = switch action {
                case .showInFinder: windows ? L10n.tr("Show in Explorer") : L10n.tr("Show in Folder")
                case .moveToTrash where windows: L10n.tr("Move to Recycle Bin")
                default: DownloadMenu.title(action, kind: DownloadMenu.Kind.named(row.name), fileName: row.name)
                }
                let item = MenuItem(action: "\(action)", title: title)
                // Windows and Linux alone: the Mac's file is renamed in Finder.
                if case .finished = row, action == .showInFinder { return [item, .init(action: "rename", title: L10n.tr("Rename…"))] }
                return [item]
            }
        }
    }

    /// What opening a file does. The system hands a page to the default browser, which may be another one.
    public enum Opening: Equatable, Sendable {
        case tab(String)
        /// A link kept in a file: the address in it, in a tab (`address(inLink:)`).
        case link
        case system
    }
    public static func opening(_ path: String, windows: Bool = HostPath.isWindows) -> Opening {
        switch (path as NSString).pathExtension.lowercased() {
        case "html", "htm", "xhtml", "xht", "shtml", "mht", "mhtml": .tab(HostPath.fileURL(path, windows: windows))
        case "url", "website": .link
        default: .system
        }
    }

    /// The web address in Windows' own link file; nil for anything else, which stays the system's.
    public static func address(inLink data: Data) -> String? {
        // The address is plain ASCII, whatever the page the rest is written in.
        for line in String(decoding: data.prefix(65_536), as: UTF8.self).split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            guard line.lowercased().hasPrefix("url=") else { continue }
            let address = String(line.dropFirst(4)), low = address.lowercased()
            return low.hasPrefix("https://") || low.hasPrefix("http://") ? address : nil
        }
        return nil
    }

    public struct MenuItem: Codable, Equatable, Sendable {
        public var action: String
        public var title: String
    }

    /// The line under a row's name.
    public func line(_ row: DownloadList.Listed, now: Date) -> String {
        switch row {
        case .finished(let e): DownloadRow.subtitle(.finished(at: e.date), now: now)
        case .live(let l): held.contains(l.id) ? L10n.tr("This file may be harmful") : DesktopLanguage.line(DownloadRow.subtitle(l.row, now: now, host: l.host))
        }
    }
}

public extension DownloadMenu.Kind {
    /// The kind of a file by its extension, where no system says (the Mac asks UTType).
    static func named(_ file: String) -> DownloadMenu.Kind? {
        switch (file as NSString).pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "webp", "avif", "heic", "heif", "bmp", "tif", "tiff", "svg", "ico", "jxl": .image
        case "dmg", "iso", "img": .diskImage
        case "pdf": .pdf
        case "mp4", "m4v", "mov", "mkv", "webm", "avi", "mpg", "mpeg", "wmv", "ogv": .movie
        case "mp3", "m4a", "aac", "wav", "flac", "ogg", "oga", "opus", "aiff", "wma": .audio
        case "zip": .zip
        case "tar", "gz", "tgz", "bz2", "xz", "zst", "7z", "rar": .archive
        default: nil
        }
    }
}

public extension DownloadList.Live {
    /// A download's row after the engine's next report on it (DownloadHistory.report).
    static func reported(_ old: DownloadList.Live?, id: UInt32, name: String, path: String, received: Int64, total: Int64, percent: Int,
                         cancelled: Bool, failed: Bool, paused: Bool, incognito: Bool = false, url: String, now: Date) -> DownloadList.Live {
        var l = old ?? .init(id: id, name: name, path: path, started: now, received: received, total: total, percent: percent, updated: now)
        l.incognito = incognito
        if let host = URL(string: url)?.host, !host.isEmpty { l.host = host }
        if !url.isEmpty { l.url = url }
        if l.sampleAt == .distantPast {
            (l.sampleBytes, l.sampleAt) = (received, now)
        } else if let speed = DownloadRow.speed(fromBytes: l.sampleBytes, at: l.sampleAt, toBytes: received, at: now) {
            // Steadied, so the time left counts down rather than jumping with each sample (#898).
            l.bytesPerSecond = DownloadRow.smoothed(l.bytesPerSecond, speed)
            (l.sampleBytes, l.sampleAt) = (received, now)
        }
        l.updated = now
        // Paused or resumed: the wait for bytes starts again.
        if received != l.received || (paused && !failed && !cancelled) != l.paused { l.moved = now }
        l.name = name
        if !path.isEmpty { l.path = path }
        l.received = received
        l.total = total
        l.percent = percent
        l.failed = failed
        l.cancelled = cancelled
        l.paused = paused && !failed && !cancelled
        // A paused download has no speed; it starts measuring again when it resumes.
        if l.paused { (l.bytesPerSecond, l.sampleAt) = (nil, .distantPast) }
        return l
    }
}

/// The desktop's trash on Linux (freedesktop.org's Trash specification 1.0): the home trash, for files on its disk.
public enum XDGTrash {
    /// Moves `path` there with the note a file manager restores it by. Throws, the file left alone, when it can't.
    public static func move(_ path: String, dataHome: String, now: Date = Date(), timeZone: TimeZone = .current) throws {
        let fm = FileManager.default, files = dataHome + "/Trash/files", info = dataHome + "/Trash/info"
        for folder in [files, info] { try fm.createDirectory(atPath: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
        let whole = (path as NSString).lastPathComponent as NSString
        var name = whole as String, n = 1
        let date = DateFormatter()
        date.locale = Locale(identifier: "en_US_POSIX")
        date.timeZone = timeZone
        date.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let quoted = path.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~/")) ?? path
        let note = Data("[Trash Info]\nPath=\(quoted)\nDeletionDate=\(date.string(from: now))\n".utf8)
        // The note takes the name first, as the specification asks: two programs never pick the same.
        while true {
            do {
                try note.write(to: URL(fileURLWithPath: "\(info)/\(name).trashinfo"), options: .withoutOverwriting)
                if !fm.fileExists(atPath: "\(files)/\(name)") { break }
                try? fm.removeItem(atPath: "\(info)/\(name).trashinfo")
            } catch {
                guard fm.fileExists(atPath: "\(info)/\(name).trashinfo") else { throw error }
            }
            n += 1
            name = whole.pathExtension.isEmpty ? "\(whole).\(n)" : "\(whole.deletingPathExtension).\(n).\(whole.pathExtension)"
        }
        do { try fm.moveItem(atPath: path, toPath: "\(files)/\(name)") } catch {
            try? fm.removeItem(atPath: "\(info)/\(name).trashinfo")
            throw error
        }
    }
}
