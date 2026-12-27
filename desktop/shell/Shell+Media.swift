import CraCore
import Foundation
import Observation

/// Library ▸ Media's files (UI/Sidebar/LibraryMedia.swift): the folders read off the main thread, one walk at a time for
/// every window's page (MediaLibrary.Scans).
@MainActor
@Observable
final class MediaScanner {
    static let shared = MediaScanner()

    nonisolated static func url(_ folder: MediaLibrary.Folder) -> URL? {
        switch folder {
        case .documents: return DesktopFolders.url(.documents)
        case .desktop: return DesktopFolders.url(.desktop)
        case .captures: return AppPaths.supportDir.appendingPathComponent("Captures", isDirectory: true)
        case .downloads: return DownloadsFolder.current
        case .screenshots:
            let named = ScreenshotFeed.folder(environment: ProcessInfo.processInfo.environment, system: nil)
            return named.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? DesktopMedia.screenshots(pictures: DesktopFolders.url(.pictures), desktop: DesktopFolders.url(.desktop)) { path in
                var folder: ObjCBool = false
                return FileManager.default.fileExists(atPath: path, isDirectory: &folder) && folder.boolValue
            }
        }
    }

    struct Request: Hashable, Sendable {
        var folders: [MediaLibrary.Folder]
        var query: String
        var hidden: Set<String>
        /// The archive, the downloads and the captures kept: the Mac's page reads again as one changes.
        var turn: Int
    }
    @ObservationIgnored private var scans = MediaLibrary.Scans<Request, UUID>()
    @ObservationIgnored private var asked: [UUID: Request] = [:]
    private(set) var generation = 0
    /// A capture came into its folder, or left it.
    var turn = 0

    /// Reads for `page` what it isn't already reading or showing.
    func want(_ request: Request, for page: UUID) {
        guard asked[page] != request else { return }
        asked[page] = request
        if let start = scans.ask(request, for: page) { scan(start) }
    }

    func files(for page: UUID) -> [MediaLibrary.File]? {
        _ = generation
        return scans.files(for: page)
    }

    /// A page gone: its files go too.
    func forget(_ page: UUID) {
        guard asked.removeValue(forKey: page) != nil else { return }
        scans.forget(page)
    }

    private func scan(_ request: Request) {
        Task.detached(priority: .utility) {
            let result = DesktopMedia.newest(in: request.folders.compactMap(Self.url), query: request.query, hidden: request.hidden)
            await MainActor.run {
                let (changed, next) = self.scans.finished(result)
                if changed { self.generation &+= 1 }
                if let next { self.scan(next) }
            }
        }
    }
}

/// What the Library tells of Media: its folders on every page, for the rail's menu, and its files on its own.
struct MediaState: Encodable {
    struct File: Encodable {
        var path: String
        var name: String
        var video: Bool
        /// The preview's "5 minutes ago".
        var age: String
        /// Changes with the file, so that its picture is read again.
        var stamp: Int
        /// No picture of it, only its kind's icon: reading it would bring it down.
        var cloud: Bool?

        init(_ file: MediaLibrary.File, now: Date) {
            (path, name, video) = (file.path, file.name, MediaLibrary.isVideo(file.path))
            (age, stamp, cloud) = (MediaPreview.age(file.date, now: now), Int(file.date.timeIntervalSince1970), file.isAway ? true : nil)
        }
    }
    var enabled: Bool
    /// Its introduction was closed: the page is empty until Yor starts again.
    var closed: Bool?
    var folders: [DesktopMedia.Folder]
    var files: [File]
    var pictureMenu: [[DesktopMedia.MenuItem]]
    var videoMenu: [[DesktopMedia.MenuItem]]
}

extension Shared {
    /// Before each telling: the folders whose files the engine may give the interface, none with Media off.
    func settleMedia() {
        let folders = (store.settings.mediaLibraryEnabled ? store.settings.mediaFolders.compactMap(MediaScanner.url).map(\.path) : []) + easelFolders
        guard folders != mediaTold, let list = try? encoder.encode(folders) else { return }
        mediaTold = folders
        tellEngine("mediaFolders", text: String(decoding: list, as: UTF8.self))
    }
}

extension Shell {
    #if os(Windows)
    private static let onWindows = true
    #else
    private static let onWindows = false
    #endif

    /// The page's files, those of its search; nil until they were read once.
    var mediaFiles: [MediaLibrary.File]? {
        MediaScanner.shared.files(for: window).map { DesktopMedia.shown($0, query: library.query, hidden: store.settings.mediaHidden) }
    }

    func mediaState(_ files: [MediaLibrary.File], now: Date) -> MediaState {
        .init(enabled: store.settings.mediaLibraryEnabled, closed: mediaContent == .nothing ? true : nil, folders: DesktopMedia.folders(store.settings),
              files: files.map { .init($0, now: now) },
              pictureMenu: DesktopMedia.menu(isVideo: false, windows: Self.onWindows), videoMenu: DesktopMedia.menu(isVideo: true, windows: Self.onWindows))
    }

    /// The introduction, its ×, or the files (MediaIntroduction).
    var mediaContent: MediaLibrary.Content { MediaLibrary.content(enabled: store.settings.mediaLibraryEnabled, introductionClosed: shared.mediaIntroductionClosed) }

    /// Before each telling: the page shown has the files it wants read, any other none.
    func settleMedia() {
        guard library.page == .media, store.settings.mediaLibraryEnabled else { return MediaScanner.shared.forget(window) }
        MediaScanner.shared.want(.init(folders: store.settings.mediaFolders, query: library.query, hidden: Set(store.settings.mediaHidden),
                                       turn: store.archive.count &+ downloads.entries.count &+ MediaScanner.shared.turn), for: window)
    }

    /// The Library's commands on Media; nil: not one of them.
    func run(media command: ShellCommand) -> Bool? {
        switch command.title {
        case "mediaOn":
            store.settings.mediaLibraryEnabled = command.on == true
        case "mediaClosed": shared.mediaIntroductionClosed = true
        case "mediaFolder":
            guard let folder = command.url.flatMap(MediaLibrary.Folder.init) else { return false }
            DesktopMedia.toggle(folder, in: &store.settings)
        case "mediaOpen", "mediaCopy", "mediaShow", "mediaHide", "mediaDrag":
            // Only what the page shows. The preview's menu on a downloaded picture does what its row's does.
            if library.page == .downloads {
                guard let path = command.url, libraryPictures.contains(where: { $0.path == path }), let row = libraryDownloads.first(where: { $0.path == path }) else { return false }
                return act(["mediaOpen": "open", "mediaCopy": "copy", "mediaShow": "showInFinder", "mediaDrag": "drag"][command.title] ?? "hide", on: row)
            }
            guard let path = command.url, mediaFiles?.contains(where: { $0.path == path }) == true else { return false }
            switch command.title {
            case "mediaOpen": order("openFile", text: path)
            case "mediaCopy": order("copyFile", text: path)
            case "mediaShow": order("showFile", text: path)
            case "mediaDrag": order("dragFile", text: path)
            default: store.settings.mediaHidden.append(path)
            }
        default: return nil
        }
        return true
    }
}
