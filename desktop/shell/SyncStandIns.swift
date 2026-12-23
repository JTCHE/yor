import CraCore
import Dispatch
import Foundation
import IOKit

// What the Mac's sync service (Services/SettingsSyncService.swift) uses of Foundation and Dispatch that is macOS's alone.
// There is no iCloud here, so every file is on disk; and no file coordinator: a sync program puts whole files in place by
// renaming them, and the service checks the hash of each against the bundle's manifest.

struct URLUbiquitousItemDownloadingStatus: Equatable { let raw: Int; static let current = Self(raw: 0), notDownloaded = Self(raw: 1) }

extension URLResourceKey { static let ubiquitousItemDownloadingStatusKey = URLResourceKey(rawValue: "NSURLUbiquitousItemDownloadingStatusKey") }
extension URLResourceValues { var ubiquitousItemDownloadingStatus: URLUbiquitousItemDownloadingStatus? { nil } }

extension FileManager {
    var ubiquityIdentityToken: Any? { nil }
    func url(forUbiquityContainerIdentifier: String?) -> URL? { nil }
    func startDownloadingUbiquitousItem(at url: URL) throws {}
}

// Entitlements are macOS's: no build here has one, so iCloud and CloudKit are never offered.
func SecTaskCreateFromSelf(_ allocator: Int?) -> Int? { nil }
func SecTaskCopyValueForEntitlement(_ task: Int, _ entitlement: CFString, _ error: Int?) -> Any? { nil }

final class NSFileAccessIntent: @unchecked Sendable {
    struct Reading: OptionSet { var rawValue = 0; static let withoutChanges = Self(rawValue: 1), immediatelyAvailableMetadataOnly = Self(rawValue: 2) }
    let url: URL
    private init(_ url: URL) { self.url = url }
    static func readingIntent(with url: URL, options: Reading = []) -> NSFileAccessIntent { .init(url) }
}

final class NSFileCoordinator {
    struct Writing: OptionSet { var rawValue = 0; static let forReplacing = Self(rawValue: 1), forDeleting = Self(rawValue: 2) }
    init(filePresenter: Any?) {}
    func coordinate(readingItemAt url: URL, options: NSFileAccessIntent.Reading, error: UnsafeMutablePointer<NSError?>?, byAccessor: (URL) -> Void) { byAccessor(url) }
    func coordinate(writingItemAt url: URL, options: Writing, error: UnsafeMutablePointer<NSError?>?, byAccessor: (URL) -> Void) { byAccessor(url) }
    func coordinate(with intents: [NSFileAccessIntent], queue: OperationQueue, byAccessor: @escaping @Sendable (Error?) -> Void) { queue.addOperation { byAccessor(nil) } }
}

/// Never made: only iCloud's own container is watched with one.
let NSMetadataQueryUbiquitousDocumentsScope = "", NSMetadataItemFSNameKey = ""
extension NSNotification.Name {
    static let NSMetadataQueryDidFinishGathering = Self("NSMetadataQueryDidFinishGathering"), NSMetadataQueryDidUpdate = Self("NSMetadataQueryDidUpdate")
    static let NSUbiquityIdentityDidChange = Self("NSUbiquityIdentityDidChange")
}
/// The query's own: Foundation has no predicate strings here.
struct NSPredicate { init(format: String, _ arguments: Any...) {} }
final class NSMetadataQuery {
    var searchScopes: [Any] = [], predicate: Any?
    func start() {}
    func stop() {}
}

#if os(Linux)
import Glibc

/// The names BundleDirectory.swift calls its reads and writes by, beside its own methods of the same names.
enum Darwin {
    /// To a socket whose other end is gone: an error, not a signal that ends the program.
    static func write(_ fd: Int32, _ bytes: UnsafeRawPointer?, _ count: Int) -> Int {
        let sent = Glibc.send(fd, bytes, count, Int32(MSG_NOSIGNAL))
        return sent < 0 && errno == ENOTSOCK ? Glibc.write(fd, bytes, count) : sent
    }
    typealias stat = Glibc.stat
    static func poll(_ files: UnsafeMutablePointer<pollfd>, _ count: Int, _ timeout: Int32) -> Int32 { Glibc.poll(files, nfds_t(count), timeout) }
    static func read(_ fd: Int32, _ bytes: UnsafeMutableRawPointer?, _ count: Int) -> Int { Glibc.read(fd, bytes, count) }
}

extension stat { var st_ctimespec: timespec { st_ctim } }

let O_EVTONLY = O_RDONLY | O_DIRECTORY | O_CLOEXEC

/// A folder's events, by inotify: an entry added, renamed or removed.
final class DispatchSourceFileSystemObject: @unchecked Sendable {
    private let notes: Int32
    private let source: DispatchSourceRead?
    private var ends: () -> Void = {}

    fileprivate init(folder: Int32, queue: DispatchQueue) {
        notes = inotify_init1(Int32(IN_CLOEXEC) | Int32(IN_NONBLOCK))
        let events = IN_CREATE | IN_MOVED_FROM | IN_MOVED_TO | IN_DELETE | IN_DELETE_SELF | IN_MOVE_SELF
        guard notes >= 0, inotify_add_watch(notes, "/proc/self/fd/\(folder)", UInt32(events)) >= 0 else {
            source = nil
            return
        }
        source = DispatchSource.makeReadSource(fileDescriptor: notes, queue: queue)
    }

    func setEventHandler(handler: @escaping () -> Void) {
        source?.setEventHandler { [notes] in
            var buffer = [UInt8](repeating: 0, count: 16 * 1024)
            while Glibc.read(notes, &buffer, buffer.count) > 0 {}
            handler()
        }
    }
    func setCancelHandler(handler: @escaping () -> Void) { ends = handler }
    func resume() {
        source?.setCancelHandler { [notes, ends] in
            close(notes)
            ends()
        }
        source?.resume()
    }
    func cancel() {
        if let source { return source.cancel() }
        if notes >= 0 { close(notes) }
        ends()
    }
}

extension DispatchSource {
    enum Entry { case write, rename, delete }
    class func makeFileSystemObjectSource(fileDescriptor: Int32, eventMask: [Entry], queue: DispatchQueue) -> DispatchSourceFileSystemObject {
        DispatchSourceFileSystemObject(folder: fileDescriptor, queue: queue)
    }
}
#endif
