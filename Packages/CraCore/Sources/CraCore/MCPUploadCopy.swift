#if canImport(Darwin)
import Darwin
#elseif os(Windows)
import WinSDK
#endif
import Foundation

/// How big the files an agent uploads (`page_upload`) can be. Cra hands the page a private copy of each, so a file can't
/// change halfway through an upload. The limits were 16 MiB a file and 64 MiB a tab while every copy was written out
/// (discussion #2660: too little for Google Drive). A clone takes no time and no room, so they are 128 times that.
public enum MCPUploadLimits {
    public static let fileBytes: Int64 = 2 << 30
    public static let tabBytes: Int64 = 8 << 30
    /// What a written copy leaves free on the disk, unless the file is small.
    public static let reservedBytes: Int64 = 1 << 30
    public static let smallBytes: Int64 = 16 << 20

    /// Whether a file of `bytes` can be staged in a tab that holds `staged` already.
    public static func allows(bytes: Int64, staged: Int64) -> Bool {
        bytes >= 0 && bytes <= fileBytes && staged >= 0 && bytes <= tabBytes - staged
    }

    /// Whether a copy that can't be a clone fits on a disk with `free` bytes left (nil: unknown).
    public static func fits(bytes: Int64, free: Int64?) -> Bool {
        guard bytes > smallBytes, let free else { return true }
        return bytes <= free - reservedBytes
    }
}

/// The private copy of one file to upload: a clone where the disk can make one (APFS, Btrfs, XFS; same volume), else written out.
public enum MCPUploadCopy {
    public enum Way: Equatable, Sendable { case clone, written }
    public enum Failure: Error, Equatable { case create, read, write, changed, cancelled, diskFull }

    /// Copies the open file `source`, which had `size` bytes when it was allowed (`MCPUploadLimits`), to the new file
    /// `destination`, readable and writable by the user alone.
    /// `clones` false always writes, as for a file on another disk.
    public static func make(from source: Int32, size: Int64, to destination: String, clones: Bool = true,
                            isCancelled: () -> Bool = { false }) throws -> Way {
        guard let before = Look(source) else { throw Failure.read }
        guard before.size == size else { throw Failure.changed }
        #if canImport(Darwin)
        if clones, fclonefileat(source, AT_FDCWD, destination, 0) == 0 {
            // A clone has the file's own flags and mode: a locked one could not be removed again.
            guard lchflags(destination, 0) == 0, chmod(destination, 0o600) == 0 else { throw Failure.create }
            var copy = stat()
            guard lstat(destination, &copy) == 0 else { throw Failure.read }
            guard Int64(copy.st_size) == before.size else { throw Failure.changed }
            return .clone
        }
        #endif
        let folder = URL(fileURLWithPath: destination).deletingLastPathComponent()
        #if canImport(Darwin)
        let free = (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]))?.volumeAvailableCapacity
        #else
        let free = ((try? FileManager.default.attributesOfFileSystem(forPath: folder.path))?[.systemFreeSize] as? NSNumber)?.int64Value
        #endif
        let fits = MCPUploadLimits.fits(bytes: before.size, free: free.map { Int64($0) })
        #if os(Linux)
        // The new file comes first there, and takes the other's bytes: a clone needs no room.
        let output = open(destination, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard output >= 0 else { throw Failure.create }
        defer { close(output) }
        if clones, ioctl(output, UInt(0x4004_9409), source) == 0 { // FICLONE
            guard let copy = Look(output) else { throw Failure.read }
            guard copy.size == before.size else { throw Failure.changed }
            return .clone
        }
        guard fits else {
            unlink(destination)
            throw Failure.diskFull
        }
        #else
        guard fits else { throw Failure.diskFull }
        #if os(Windows)
        var output: Int32 = -1
        let refused = destination.withCString(encodedAs: UTF16.self) {
            _wsopen_s(&output, $0, _O_WRONLY | _O_CREAT | _O_EXCL | _O_BINARY | _O_NOINHERIT, _SH_DENYNO, _S_IREAD | _S_IWRITE)
        }
        guard refused == 0, output >= 0 else { throw Failure.create }
        defer { _close(output) }
        func read(_ fd: Int32, _ to: UnsafeMutableRawPointer, _ count: Int) -> Int { Int(_read(fd, to, UInt32(count))) }
        func write(_ fd: Int32, _ from: UnsafeRawPointer, _ count: Int) -> Int { Int(_write(fd, from, UInt32(count))) }
        #else
        let output = open(destination, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard output >= 0 else { throw Failure.create }
        defer { close(output) }
        #endif
        #endif
        var remaining = Int(before.size), buffer = [UInt8](repeating: 0, count: 1 << 18)
        while remaining > 0 {
            guard !isCancelled() else { throw Failure.cancelled }
            let count = read(source, &buffer, min(remaining, buffer.count))
            guard count > 0 else { throw Failure.changed }
            var offset = 0
            while offset < count {
                let written = buffer.withUnsafeBytes { write(output, $0.baseAddress!.advanced(by: offset), count - offset) }
                guard written > 0 else { throw errno == ENOSPC ? Failure.diskFull : Failure.write }
                offset += written
            }
            remaining -= count
        }
        guard Look(source) == before else { throw Failure.changed }
        return .written
    }

    /// What tells that an open file changed.
    private struct Look: Equatable {
        let size: Int64, seconds: Int64, nanoseconds: Int64
        #if os(Windows)
        init?(_ fd: Int32) {
            var basic = FILE_BASIC_INFO(), standard = FILE_STANDARD_INFO()
            guard let file = HANDLE(bitPattern: _get_osfhandle(fd)), file != INVALID_HANDLE_VALUE,
                  GetFileInformationByHandleEx(file, FileBasicInfo, &basic, DWORD(MemoryLayout<FILE_BASIC_INFO>.size)),
                  GetFileInformationByHandleEx(file, FileStandardInfo, &standard, DWORD(MemoryLayout<FILE_STANDARD_INFO>.size)) else { return nil }
            let ticks = basic.LastWriteTime.QuadPart // 100 ns
            (size, seconds, nanoseconds) = (standard.EndOfFile.QuadPart, ticks / 10_000_000, ticks % 10_000_000 * 100)
        }
        #else
        init?(_ fd: Int32) {
            var info = stat()
            guard fstat(fd, &info) == 0 else { return nil }
            #if canImport(Darwin)
            let changed = info.st_mtimespec
            #else
            let changed = info.st_mtim
            #endif
            (size, seconds, nanoseconds) = (Int64(info.st_size), Int64(changed.tv_sec), Int64(changed.tv_nsec))
        }
        #endif
    }
}
