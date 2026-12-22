#if os(Windows)
import Foundation
import WinSDK

/// The Mac's BundleDirectory (Services/BundleDirectory.swift) on Windows, whose C runtime has no openat: each folder on the
/// way is checked by its path for being a link before it is used. The Mac's holds them open, so a peer that swaps a folder
/// for a link between the check and the use gets past this one. Making a link takes a right a sync program has no use for.
final class BundleDirectory {
    private let url: URL

    init(_ folder: URL, path: [String] = [], create: Bool = false) throws {
        guard Self.kind(folder, throughLinks: true) == .folder else { throw POSIXError(.ENOENT) }
        var at = folder
        for name in path {
            at.appendPathComponent(name, isDirectory: true)
            if Self.kind(at) == nil, create { try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: false) }
            switch Self.kind(at) {
            case .folder: break
            case .link: throw POSIXError(.EPERM)   // no ELOOP here
            case nil: throw POSIXError(.ENOENT)
            default: throw POSIXError(.ENOTDIR)
            }
        }
        url = at
    }

    private init(url: URL) { self.url = url }

    private enum Kind { case file, folder, link, other }

    /// nil: nothing there. A link is a symbolic link or a junction; a file OneDrive keeps online is a reparse point too, and a file.
    private static func kind(_ url: URL, throughLinks: Bool = false) -> Kind? {
        var found = WIN32_FIND_DATAW()
        let attributes = wide(url.path) { GetFileAttributesW($0) }
        guard attributes != INVALID_FILE_ATTRIBUTES else { return nil }
        if !throughLinks, attributes & DWORD(FILE_ATTRIBUTE_REPARSE_POINT) != 0 {
            let search = wide(url.path) { FindFirstFileW($0, &found) }
            guard let search, search != INVALID_HANDLE_VALUE else { return .other }
            FindClose(search)
            // IsReparseTagNameSurrogate: it stands for another name.
            if found.dwReserved0 & 0x2000_0000 != 0 { return .link }
        }
        if attributes & DWORD(FILE_ATTRIBUTE_DIRECTORY) != 0 { return .folder }
        return attributes & DWORD(FILE_ATTRIBUTE_DEVICE) != 0 ? .other : .file
    }

    static func write(_ data: Data, to path: String, in folder: URL) throws {
        var parts = path.split(separator: "/").map(String.init)
        guard let name = parts.popLast() else { throw POSIXError(.EINVAL) }
        try BundleDirectory(folder, path: parts, create: true).write(data, as: name)
    }

    /// A temp file beside `name`, on disk, then renamed over it: a link there is replaced, not followed.
    func write(_ data: Data, as name: String) throws {
        let temp = url.appendingPathComponent(".\(name).\(UUID().uuidString)\(Self.tempSuffix)")
        do {
            try data.write(to: temp, options: .withoutOverwriting)
            let file = try FileHandle(forWritingTo: temp)
            defer { try? file.close() }
            try file.synchronize()
        } catch {
            try? FileManager.default.removeItem(at: temp)
            throw error
        }
        guard rename(temp.path, url.appendingPathComponent(name).path) == 0 else {
            try? FileManager.default.removeItem(at: temp)
            throw POSIXError(.EACCES)
        }
    }

    static func read(_ path: String, in folder: URL) -> Data? {
        var parts = path.split(separator: "/").map(String.init)
        guard let name = parts.popLast() else { return nil }
        return (try? BundleDirectory(folder, path: parts))?.read(name)
    }

    func read(_ name: String) -> Data? {
        let file = url.appendingPathComponent(name)
        return Self.kind(file) == .file ? try? Data(contentsOf: file) : nil
    }

    private static let tempSuffix = ".tmp"

    static func leftOver(_ name: String) -> String? {
        guard name.hasPrefix("."), name.hasSuffix(tempSuffix) else { return nil }
        let core = name.dropFirst().dropLast(tempSuffix.count)
        guard let dot = core.lastIndex(of: "."), UUID(uuidString: String(core[core.index(after: dot)...])) != nil else { return nil }
        return String(core[..<dot])
    }

    func folder(_ name: String) -> BundleDirectory? {
        let next = url.appendingPathComponent(name, isDirectory: true)
        return Self.kind(next) == .folder ? BundleDirectory(url: next) : nil
    }

    func names() -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? [] }

    func isFile(_ name: String) -> Bool? {
        switch Self.kind(url.appendingPathComponent(name)) {
        case .file: true
        case .link: false
        default: nil
        }
    }

    @discardableResult
    func remove(_ name: String, folder: Bool = false) -> Bool {
        // Neither goes through a link, and a folder goes only when it is empty.
        wide(url.appendingPathComponent(name).path) { folder ? RemoveDirectoryW($0) : DeleteFileW($0) }
    }
}
#endif
