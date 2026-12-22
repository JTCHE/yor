import Foundation

/// Library ▸ Media (MediaLibrary) on Windows and Linux: where its folders are, what its menus have, and the Mac's
/// measures for the interface, as `desktop/ui/src/media.json`.
public enum DesktopMedia {
    /// Where the system keeps screenshots: its Screenshots folder among the pictures (GNOME's, Spectacle's, Windows'),
    /// else the Desktop, the Mac's own place for them.
    public static func screenshots(pictures: URL?, desktop: URL?, isFolder: (String) -> Bool) -> URL? {
        guard let folder = pictures?.appendingPathComponent("Screenshots", isDirectory: true), isFolder(folder.path) else { return desktop }
        return folder
    }

    public struct MenuItem: Codable, Equatable, Sendable {
        /// The Library's action it sends with the file (`run(library:)`).
        public var action: String
        public var title: String
    }

    /// MediaMenu without iMessage and AirDrop, which are the Mac's; in groups with a line between.
    public static func menu(isVideo: Bool, windows: Bool) -> [[MenuItem]] {
        MediaLibrary.Action.allCases.compactMap { action in
            let title = action.title(isVideo: isVideo)
            return switch action {
            case .copy: [.init(action: "mediaCopy", title: title)]
            case .sendMessage, .airDrop: nil
            case .showInFinder: [.init(action: "mediaShow", title: windows ? L10n.tr("Show in Explorer") : L10n.tr("Show in Folder"))]
            case .hide: [.init(action: "mediaHide", title: title)]
            }
        }
    }

    public struct Folder: Codable, Equatable, Sendable {
        public var id: MediaLibrary.Folder
        public var title: String
        public var on: Bool
    }
    /// The Media button's "Show media" menu (LibraryView.mediaFoldersMenu).
    public static func folders(_ settings: AppSettings) -> [Folder] {
        MediaLibrary.Folder.allCases.map { .init(id: $0, title: $0.title, on: settings.mediaFolders.contains($0)) }
    }
    public static func toggle(_ folder: MediaLibrary.Folder, in settings: inout AppSettings) {
        if settings.mediaFolders.contains(folder) { settings.mediaFolders.removeAll { $0 == folder } } else { settings.mediaFolders.append(folder) }
    }

    /// What `scan` found, as the grid shows it now: a file hidden since is gone at once.
    public static func shown(_ scanned: [MediaLibrary.File], query: String, hidden: [String]) -> [MediaLibrary.File] {
        MediaLibrary.shown(scanned, query: query, hidden: Set(hidden))
    }

    /// The page without a tile, in the Mac's words (LibraryView.reload).
    public static func empty(scanned: [MediaLibrary.File], query: String) -> (title: String, detail: String?) {
        let state = MediaLibrary.emptyState(scanned: scanned, query: query)
        return (state.title, state.explains ? L10n.tr("Screenshots, pictures and videos in the folders you show appear here.") : nil)
    }

    /// The newest media at the top level of `folders`, as MediaFolderScan reads them on the Mac: files alone, no link, each
    /// folder once whatever name it is reached by.
    public static func newest(in folders: [URL], query: String = "", hidden: Set<String> = [], limit: Int = 500) -> [MediaLibrary.File] {
        var newest = MediaLibrary.Newest(query: query, hidden: hidden, limit: limit), read = Set<String>()
        #if canImport(Darwin)
        let files = FileManager.default
        #endif
        for folder in folders where read.insert(folder.resolvingSymlinksInPath().path).inserted {
            #if canImport(Darwin)
            for name in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] {
                let path = folder.appendingPathComponent(name).path
                guard newest.wants(path), let about = try? files.attributesOfItem(atPath: path), about[.type] as? FileAttributeType == .typeRegular,
                      let date = about[.modificationDate] as? Date else { continue }
                newest.add(.init(path: path, date: date))
            }
            #else
            FolderFiles.each(in: folder.path) { file in
                let path = folder.path + "/" + file.name
                if file.kind == .file, newest.wants(path) { newest.add(.init(path: path, date: file.date, isAway: file.onDisk == .away)) }
            }
            #endif
        }
        return newest.files
    }

    // MARK: The interface's measures

    /// MediaGridMetrics and MediaTile (Sources/Cra/UI/Sidebar/LibraryMedia.swift); the test compares them.
    struct Grid: Encodable {
        var gap = 16.0, inset = 12.0, rowGap = 8.0, bottomPadding = 4.0, viewportOffset = 1.0, tile = 138.0, padding = 13.0, frame = 4.0, rimRadius = 2.0, hoverScale = 1.05
        var hoverDuration = EaselTileHover.duration
    }
    struct Preview: Encodable {
        var side = Double(MediaPreview.sideInset), top = Double(MediaPreview.topInset), header = Double(MediaPreview.headerHeight), inset = Double(MediaPreview.mediaInset)
        var corner = Double(MediaPreview.cornerRadius), open = MediaPreview.openDuration, close = MediaPreview.closeDuration
        // As it is written: a Float's own digits.
        var curve = [MediaPreview.curve.0, MediaPreview.curve.1, MediaPreview.curve.2, MediaPreview.curve.3]
    }
    struct Look: Encodable { var grid = Grid(), preview = Preview() }
    public static var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return String(decoding: (try? encoder.encode(Look())) ?? Data(), as: UTF8.self) + "\n"
    }
}
