#if os(Windows)
import Dispatch
import Foundation
import WinSDK

// What the Mac's files (Persistence, CraLog and SettingsSyncService, unchanged) call of POSIX, on Windows' own calls. A
// name declared here is found before the C runtime's.

/// A path in Win32's own form; past 260 characters it wants the prefix, as Foundation gives it.
func wide<T>(_ path: String, _ body: (UnsafePointer<WCHAR>) -> T) -> T {
    let path = path.replacingOccurrences(of: "/", with: "\\"), long = path.utf16.count >= 248 && path.dropFirst().hasPrefix(":\\")
    return ((long ? #"\\?\"# : "") + path).withCString(encodedAs: UTF16.self, body)
}

/// POSIX's rename puts the file over one that is there, in one step; the C runtime's refuses.
func rename(_ from: String, _ to: String) -> Int32 {
    let flags = DWORD(MOVEFILE_REPLACE_EXISTING) | DWORD(MOVEFILE_WRITE_THROUGH)
    // A virus scanner or a sync program can hold either file for a moment.
    for wait: DWORD in [0, 10, 40, 160] {
        if wait > 0 { Sleep(wait) }
        if wide(from, { from in wide(to) { MoveFileExW(from, $0, flags) } }) { return 0 }
        let error = GetLastError()
        guard error == DWORD(ERROR_ACCESS_DENIED) || error == DWORD(ERROR_SHARING_VIOLATION) else { break }
    }
    _ = _set_errno(EACCES)
    return -1
}

/// Starts a program by its whole command line, written as it is: Foundation's Process puts quotes of its own.
func startProgram(_ line: String) {
    var units = Array(line.utf16) + [0], start = STARTUPINFOW(), made = PROCESS_INFORMATION()
    start.cb = DWORD(MemoryLayout<STARTUPINFOW>.size)
    guard CreateProcessW(nil, &units, nil, nil, false, DWORD(CREATE_NEW_PROCESS_GROUP), nil, nil, &start, &made) else { return }
    CloseHandle(made.hThread)
    CloseHandle(made.hProcess)
}

/// A second name for the file, which NTFS has too; the caller copies where the disk has none.
func link(_ from: String, _ to: String) -> Int32 {
    wide(from) { from in wide(to) { CreateHardLinkW($0, from, nil) } } ? 0 : -1
}

/// Tells this computer's accounts apart in SettingsSync.deviceSeed: Windows numbers them otherwise, so a hash of the account's name.
func getuid() -> UInt32 {
    let env = ProcessInfo.processInfo.environment
    return "\(env["USERDOMAIN"] ?? "")\\\(env["USERNAME"] ?? "")".lowercased().utf8.reduce(2_166_136_261) { ($0 ^ UInt32($1)) &* 16_777_619 }
}
func getpid() -> Int32 { Int32(bitPattern: GetCurrentProcessId()) }

let O_WRONLY = _O_WRONLY, O_APPEND = _O_APPEND, O_CREAT = _O_CREAT, O_CLOEXEC = _O_NOINHERIT
let CLOCK_MONOTONIC_RAW: Int32 = 4
let O_EVTONLY: Int32 = 1 << 30
let F_DUPFD_CLOEXEC: Int32 = 1
let SIGTRAP = SIGABRT   // CraLog's trap in a debug build

/// A log file's descriptor, or with O_EVTONLY a number that stands for a folder to watch.
func open(_ path: String, _ flags: Int32, _ mode: Int32 = 0) -> Int32 {
    if flags & O_EVTONLY != 0 { return WatchedFolders.add(path) }
    var file: Int32 = -1
    let shares = Int32(_SH_DENYNO), rights = Int32(_S_IREAD | _S_IWRITE)
    return wide(path) { _wsopen_s(&file, $0, flags | _O_BINARY, shares, rights) } == 0 ? file : -1
}

/// Chromium's low descriptors are the Mac's concern: the same file again is enough.
func fcntl(_ file: Int32, _ command: Int32, _ from: Int32) -> Int32 { command == F_DUPFD_CLOEXEC ? _dup(file) : -1 }

@discardableResult func close(_ file: Int32) -> Int32 { WatchedFolders.remove(file) ? 0 : _close(file) }

/// The names SettingsSyncService calls macOS's by.
enum Darwin {
    struct stat { var st_ctimespec = (tv_sec: Int64(0), tv_nsec: Int64(0)) }
}

/// Only when the file's attributes last changed.
func lstat(_ path: String, _ found: inout Darwin.stat) -> Int32 {
    let share = DWORD(FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE), flags = DWORD(FILE_FLAG_BACKUP_SEMANTICS) | DWORD(FILE_FLAG_OPEN_REPARSE_POINT)
    let file = wide(path) { CreateFileW($0, DWORD(FILE_READ_ATTRIBUTES), share, nil, DWORD(OPEN_EXISTING), flags, nil) }
    guard let file, file != INVALID_HANDLE_VALUE else { return -1 }
    defer { CloseHandle(file) }
    var info = FILE_BASIC_INFO()
    guard GetFileInformationByHandleEx(file, FileBasicInfo, &info, DWORD(MemoryLayout<FILE_BASIC_INFO>.size)) else { return -1 }
    // Tenths of a microsecond since 1601.
    let ticks = info.ChangeTime.QuadPart - 116_444_736_000_000_000
    found.st_ctimespec = (ticks / 10_000_000, ticks % 10_000_000 * 100)
    return 0
}

private enum WatchedFolders {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var paths: [Int32: String] = [:], last = O_EVTONLY

    static func add(_ path: String) -> Int32 {
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &folder), folder.boolValue else { return -1 }
        return lock.withLock {
            last += 1
            paths[last] = path
            return last
        }
    }
    static func remove(_ id: Int32) -> Bool { lock.withLock { paths.removeValue(forKey: id) != nil } }
    static func path(_ id: Int32) -> String? { lock.withLock { paths[id] } }
}

/// A folder's events: an entry added, renamed or removed. A thread waits for them, as nothing here ends up in the process's
/// message loop.
final class DispatchSourceFileSystemObject: @unchecked Sendable {
    private let changes: HANDLE?, stop: HANDLE?
    private let queue: DispatchQueue
    private var changed: () -> Void = {}, ends: () -> Void = {}

    fileprivate init(folder: Int32, queue: DispatchQueue) {
        self.queue = queue
        let events = DWORD(FILE_NOTIFY_CHANGE_FILE_NAME) | DWORD(FILE_NOTIFY_CHANGE_DIR_NAME)
        let found = WatchedFolders.path(folder).flatMap { path in wide(path) { FindFirstChangeNotificationW($0, false, events) } }
        changes = found == INVALID_HANDLE_VALUE ? nil : found
        stop = CreateEventW(nil, true, false, nil)
    }

    func setEventHandler(handler: @escaping () -> Void) { changed = handler }
    func setCancelHandler(handler: @escaping () -> Void) { ends = handler }

    func resume() {
        let thread = Thread { [self] in
            if let changes, let stop {
                var both: [HANDLE?] = [stop, changes]
                while WaitForMultipleObjects(2, &both, false, INFINITE) == WAIT_OBJECT_0 + 1 {
                    queue.async(execute: changed)
                    guard FindNextChangeNotification(changes) else { break }
                }
                WaitForSingleObject(stop, INFINITE)
                FindCloseChangeNotification(changes)
            }
            if let stop { CloseHandle(stop) }
            queue.async(execute: ends)
        }
        thread.name = "Cra folder watch"
        thread.start()
    }

    /// Once, after `resume`.
    func cancel() { if let stop { SetEvent(stop) } }
}

extension DispatchSource {
    enum Entry { case write, rename, delete }
    class func makeFileSystemObjectSource(fileDescriptor: Int32, eventMask: [Entry], queue: DispatchQueue) -> DispatchSourceFileSystemObject {
        DispatchSourceFileSystemObject(folder: fileDescriptor, queue: queue)
    }
}

/// Where a file of this process is: the program, or a library by its name.
enum WindowsModule {
    static func path(of library: String?) -> String? {
        let module: HMODULE?
        if let library {
            module = library.withCString(encodedAs: UTF16.self) { GetModuleHandleW($0) }
            guard module != nil else { return nil }
        } else { module = nil }
        var name = [WCHAR](repeating: 0, count: 32_768)
        let length = GetModuleFileNameW(module, &name, DWORD(name.count))
        return length > 0 && Int(length) < name.count ? String(decoding: name[..<Int(length)], as: UTF16.self) : nil
    }
}

/// The person's own part of the registry.
enum Registry {
    private static func read(_ key: String, _ name: String, _ type: Int32) -> [UInt8]? {
        key.withCString(encodedAs: UTF16.self) { key in
            name.withCString(encodedAs: UTF16.self) { name in
                var size: DWORD = 0
                guard RegGetValueW(HKEY_CURRENT_USER, key, name, DWORD(type), nil, nil, &size) == ERROR_SUCCESS, size > 0 else { return nil }
                var data = [UInt8](repeating: 0, count: Int(size))
                guard RegGetValueW(HKEY_CURRENT_USER, key, name, DWORD(type), nil, &data, &size) == ERROR_SUCCESS else { return nil }
                return Array(data.prefix(Int(size)))
            }
        }
    }

    static func bytes(_ key: String, _ name: String) -> [UInt8]? { read(key, name, RRF_RT_REG_BINARY) }
    static func string(_ key: String, _ name: String) -> String? {
        read(key, name, RRF_RT_REG_SZ).map { data in
            let units = stride(from: 0, to: data.count - 1, by: 2).map { UInt16(data[$0]) | UInt16(data[$0 + 1]) << 8 }
            return String(decoding: units.prefix { $0 != 0 }, as: UTF16.self)
        }
    }

    static func set(_ key: String, _ name: String, _ value: String) -> Bool {
        key.withCString(encodedAs: UTF16.self) { key in
            name.withCString(encodedAs: UTF16.self) { name in
                value.withCString(encodedAs: UTF16.self) {
                    RegSetKeyValueW(HKEY_CURRENT_USER, key, name, DWORD(REG_SZ), $0, DWORD((value.utf16.count + 1) * 2)) == ERROR_SUCCESS
                }
            }
        }
    }

    static func remove(_ key: String, _ name: String) {
        key.withCString(encodedAs: UTF16.self) { key in name.withCString(encodedAs: UTF16.self) { _ = RegDeleteKeyValueW(HKEY_CURRENT_USER, key, $0) } }
    }
}
#endif
