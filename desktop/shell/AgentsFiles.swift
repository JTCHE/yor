#if os(Windows)
import Foundation
import WinSDK

// The files the agents' server keeps and reads (Services/MCPTransfers.swift, MCPPage.swift and MCPCommandLineSetup.swift), whose
// POSIX calls are told here with Windows' own. The data folder and what is in it are this person's alone by the rights they
// inherit, where the Mac says so in each file's mode: a mode here is what those rights amount to.

let O_RDONLY = _O_RDONLY, O_RDWR = _O_RDWR, O_EXCL = _O_EXCL
let O_DIRECTORY: Int32 = 1 << 26, O_NOFOLLOW: Int32 = 1 << 27
let S_IFMT: mode_t = 0o170000, S_IFDIR: mode_t = 0o040000, S_IFREG: mode_t = 0o100000, S_IFLNK: mode_t = 0o120000

typealias stat = FileStat
struct FileStat {
    var st_mode: mode_t = 0, st_uid: uid_t = 0, st_size: Int64 = 0
    var st_ctimespec = (tv_sec: Int64(0), tv_nsec: Int64(0)), st_mtimespec = (tv_sec: Int64(0), tv_nsec: Int64(0))

    fileprivate init?(_ file: HANDLE) {
        var basic = FILE_BASIC_INFO(), standard = FILE_STANDARD_INFO()
        guard GetFileInformationByHandleEx(file, FileBasicInfo, &basic, DWORD(MemoryLayout<FILE_BASIC_INFO>.size)),
              GetFileInformationByHandleEx(file, FileStandardInfo, &standard, DWORD(MemoryLayout<FILE_STANDARD_INFO>.size)) else { return nil }
        // Tenths of a microsecond since 1601.
        func time(_ ticks: Int64) -> (tv_sec: Int64, tv_nsec: Int64) {
            let ticks = ticks - 116_444_736_000_000_000
            return (ticks / 10_000_000, ticks % 10_000_000 * 100)
        }
        let link = basic.FileAttributes & DWORD(FILE_ATTRIBUTE_REPARSE_POINT) != 0, folder = basic.FileAttributes & DWORD(FILE_ATTRIBUTE_DIRECTORY) != 0
        st_mode = link ? S_IFLNK | 0o700 : folder ? S_IFDIR | 0o700 : S_IFREG | 0o600
        (st_uid, st_size) = (getuid(), standard.EndOfFile.QuadPart)
        (st_ctimespec, st_mtimespec) = (time(basic.ChangeTime.QuadPart), time(basic.LastWriteTime.QuadPart))
    }
    init() {}
}

/// The link itself, not what it leads to.
func lstat(_ path: String, _ found: inout FileStat) -> Int32 {
    let share = DWORD(FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE), flags = DWORD(FILE_FLAG_BACKUP_SEMANTICS) | DWORD(FILE_FLAG_OPEN_REPARSE_POINT)
    let file = wide(path) { CreateFileW($0, DWORD(FILE_READ_ATTRIBUTES), share, nil, DWORD(OPEN_EXISTING), flags, nil) }
    guard let file, file != INVALID_HANDLE_VALUE else { _ = _set_errno(ENOENT); return -1 }
    defer { CloseHandle(file) }
    guard let told = FileStat(file) else { return -1 }
    found = told
    return 0
}
func fstat(_ fd: Int32, _ found: inout FileStat) -> Int32 {
    if let folder = HeldFolders.path(fd) { return lstat(folder, &found) }
    guard let file = HANDLE(bitPattern: _get_osfhandle(fd)), file != INVALID_HANDLE_VALUE, let told = FileStat(file) else { return -1 }
    found = told
    return 0
}

/// A folder held open, for the files made in it: Windows' C library has none.
enum HeldFolders {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var paths: [Int32: String] = [:], last: Int32 = 1 << 28
    static func add(_ path: String) -> Int32 { lock.withLock { last += 1; paths[last] = path; return last } }
    static func path(_ fd: Int32) -> String? { fd > 1 << 28 ? lock.withLock { paths[fd] } : nil }
    static func remove(_ fd: Int32) -> Bool { fd > 1 << 28 && lock.withLock { paths.removeValue(forKey: fd) != nil } }
}
/// A folder, or -1 for a link; nil: a file, which opens as any other.
func openSpecial(_ path: String, _ flags: Int32) -> Int32? {
    var found = FileStat()
    guard lstat(path, &found) == 0 else { return flags & O_DIRECTORY != 0 ? -1 : nil }
    guard found.st_mode & S_IFMT != S_IFLNK else { return -1 }
    guard flags & O_DIRECTORY != 0 else { return nil }
    return found.st_mode & S_IFMT == S_IFDIR ? HeldFolders.add(path) : -1
}
private func within(_ fd: Int32, _ name: String) -> String? {
    name.contains("/") || name.contains("\\") || name.contains(":") ? nil : HeldFolders.path(fd).map { $0 + "/" + name }
}
func mkdir(_ path: String, _ mode: mode_t) -> Int32 {
    if wide(path, { CreateDirectoryW($0, nil) }) { return 0 }
    _ = _set_errno(GetLastError() == DWORD(ERROR_ALREADY_EXISTS) ? EEXIST : EACCES)
    return -1
}
func mkdirat(_ fd: Int32, _ name: String, _ mode: mode_t) -> Int32 { within(fd, name).map { mkdir($0, mode) } ?? -1 }
func openat(_ fd: Int32, _ name: String, _ flags: Int32, _ mode: Int32) -> Int32 { within(fd, name).map { open($0, flags, mode) } ?? -1 }
func unlinkat(_ fd: Int32, _ name: String, _ flags: Int32) -> Int32 { within(fd, name).map(unlink) ?? -1 }
@discardableResult func unlink(_ path: String) -> Int32 { wide(path) { DeleteFileW($0) } ? 0 : -1 }
func fchmod(_ fd: Int32, _ mode: mode_t) -> Int32 { 0 }
@_disfavoredOverload func open(_ path: String, _ flags: Int32, _ mode: mode_t) -> Int32 { open(path, flags, Int32(mode)) }

func read(_ fd: Int32, _ to: UnsafeMutableRawPointer?, _ count: Int) -> Int {
    guard let to else { return -1 }
    if let pipe = AgentPipes.pipe(fd) { return pipe.read(to, count) }
    return Int(_read(fd, to, UInt32(min(count, 1 << 20))))
}
func write(_ fd: Int32, _ from: UnsafeRawPointer?, _ count: Int) -> Int {
    guard let from else { return count == 0 ? 0 : -1 }
    if let pipe = AgentPipes.pipe(fd) { return pipe.write(Data(bytes: from, count: count)) }
    return Int(_write(fd, from, UInt32(min(count, 1 << 20))))
}
#endif
