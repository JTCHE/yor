#if !canImport(Darwin)
import Foundation
#if os(Windows)
import WinSDK
#endif

/// A folder's files on Windows and Linux, from what the folder itself says of them: none is opened. Foundation opens each
/// one to tell its date, and a file that OneDrive or another cloud keeps for itself may then be brought down.
public enum FolderFiles {
    public struct File: Equatable, Sendable {
        public enum Kind: Sendable { case file, folder, link }
        public var name: String
        public var kind: Kind
        public var date: Date
        public var onDisk: OnDisk
    }

    /// What may be done with a file without asking the disk again.
    public enum OnDisk: Equatable, Sendable {
        case here
        /// In a cloud's care: reading it brings it down, which takes its time or fails.
        case away
        case gone
    }

    /// Windows' attributes and, of a reparse point, its tag. A cloud's file is a reparse point as well, and no link.
    static func read(attributes: UInt32, tag: UInt32) -> (kind: File.Kind, onDisk: OnDisk) {
        let isLink = attributes & 0x400 != 0 && [0xA000_000C, 0xA000_0003].contains(tag)
        // OFFLINE, RECALL_ON_OPEN, RECALL_ON_DATA_ACCESS
        return (isLink ? .link : attributes & 0x10 != 0 ? .folder : .file, attributes & (0x1000 | 0x4_0000 | 0x40_0000) != 0 ? .away : .here)
    }

    /// Windows counts tenths of microseconds from 1601.
    static func date(filetime: UInt64) -> Date { Date(timeIntervalSince1970: Double(filetime) / 10_000_000 - 11_644_473_600) }

    /// A test's stand-in for a cloud's files, which only Windows has: those with this in their name.
    static let testKey = "CRA_TEST_CLOUD_FILES"
    private static let pretended = ProcessInfo.processInfo.environment[testKey].flatMap { $0.isEmpty ? nil : $0 }
    private static func pretends(_ name: String) -> Bool { pretended.map(name.contains) ?? false }

    /// Each file right in `folder`, those Windows hides left out; none for a folder that can't be read. Not for the main
    /// thread: a folder of a network or a cloud can take its time.
    public static func each(in folder: String, _ body: (File) -> Void) {
        #if os(Windows)
        var found = WIN32_FIND_DATAW()
        let all = folder.hasSuffix("/") || folder.hasSuffix("\\") ? folder + "*" : folder + "/*"
        guard let search = wide(all, { FindFirstFileExW($0, FindExInfoBasic, &found, FindExSearchNameMatch, nil, DWORD(FIND_FIRST_EX_LARGE_FETCH)) }),
              search != INVALID_HANDLE_VALUE else { return }
        defer { FindClose(search) }
        repeat {
            let name = withUnsafeBytes(of: found.cFileName) { String(decoding: $0.bindMemory(to: UInt16.self).prefix { $0 != 0 }, as: UTF16.self) }
            guard name != ".", name != "..", found.dwFileAttributes & 0x2 == 0 else { continue }
            let (kind, onDisk) = read(attributes: found.dwFileAttributes, tag: found.dwReserved0)
            let time = UInt64(found.ftLastWriteTime.dwHighDateTime) << 32 | UInt64(found.ftLastWriteTime.dwLowDateTime)
            body(File(name: name, kind: kind, date: date(filetime: time), onDisk: pretends(name) ? .away : onDisk))
        } while FindNextFileW(search, &found)
        #else
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] {
            guard let about = try? FileManager.default.attributesOfItem(atPath: folder + "/" + name), let date = about[.modificationDate] as? Date else { continue }
            let kind: File.Kind
            switch about[.type] as? FileAttributeType {
            case .typeRegular: kind = .file
            case .typeDirectory: kind = .folder
            case .typeSymbolicLink: kind = .link
            default: continue
            }
            body(File(name: name, kind: kind, date: date, onDisk: pretends(name) ? .away : .here))
        }
        #endif
    }

    /// The same of one path, a link's own file left alone. Not for the main thread either.
    public static func onDisk(_ path: String) -> OnDisk {
        let isAway = pretends((path as NSString).lastPathComponent)
        #if os(Windows)
        let attributes = wide(path) { GetFileAttributesW($0) }
        guard attributes != INVALID_FILE_ATTRIBUTES else { return .gone }
        return isAway ? .away : read(attributes: attributes, tag: 0).onDisk
        #else
        return !FileManager.default.fileExists(atPath: path) ? .gone : isAway ? .away : .here
        #endif
    }

    #if os(Windows)
    /// A path in Win32's own form; past 260 characters it wants the prefix.
    private static func wide<T>(_ path: String, _ body: (UnsafePointer<WCHAR>) -> T) -> T {
        let path = path.replacingOccurrences(of: "/", with: "\\"), isLong = path.utf16.count >= 248 && path.dropFirst().hasPrefix(":\\")
        return ((isLong ? #"\\?\"# : "") + path).withCString(encodedAs: UTF16.self, body)
    }
    #endif
}
#endif
