#if !canImport(Darwin)
import CraCore
import Foundation
#if os(Windows)
import WinSDK
#else
import Glibc
#endif

/// Who is at the other end of an agent's connection (the Mac's Services/MCPPeer.swift): the program that started Yor's helper,
/// yor-mcp, by its place on the disk (MCPProcessChain).
struct MCPPeer {
    let signer: String
    let via: String
    let path: String?
    /// macOS signs programs; there is none here.
    let signingID: String?
    var launcher = ""
    var agent: String?

    private static let unknown = MCPPeer(signer: "unknown", via: "", path: nil, signingID: nil)

    @MainActor
    static func of(socket fd: Int32) -> MCPPeer {
        guard let peer = AgentProcesses.peer(of: fd) else { return unknown }
        let found = MCPProcessChain.launcher(of: peer, direct: { MCPProcessChain.direct(path: $0, isOwnFile: AgentHelper.isOwn($0, of: peer), helper: AgentHelper.name) }, process: AgentProcesses.process)
        // Its number was its own all along: it is still at the other end.
        guard let found, MCPConnection.peerIsOpen(fd) else { return unknown }
        return MCPPeer(signer: found.signer, via: found.via, path: found.path, signingID: nil, launcher: found.run, agent: found.agent)
    }
}

/// yor-mcp, the program agents start: beside this library.
enum AgentHelper {
    static let name = "yor-mcp"
    static var url: URL? {
        #if os(Windows)
        Bundle.main.resourceURL?.appendingPathComponent(name + ".exe")
        #else
        Bundle.main.resourceURL?.appendingPathComponent(name)
        #endif
    }
    private static let bytes: Data? = url.flatMap { try? Data(contentsOf: $0) }

    /// Another copy of the same version, as each AppImage that runs has its own.
    static func isOwn(_ path: String, of pid: Int32) -> Bool {
        guard let url, let bytes else { return false }
        if MCPProcessChain.same(path, url.path) { return true }
        guard MCPProcessChain.direct(path: path, isOwnFile: false, helper: name) == .impostor else { return false }
        return (try? Data(contentsOf: URL(fileURLWithPath: AgentProcesses.file(of: pid, at: path)))) == bytes
    }
}

enum AgentProcesses {
    #if os(Windows)
    static func peer(of fd: Int32) -> Int32? { AgentPipes.peer(fd) }
    static func file(of pid: Int32, at path: String) -> String { path }

    static func process(_ id: Int32) -> MCPProcessChain.Process? {
        guard id > 0, let handle = OpenProcess(DWORD(PROCESS_QUERY_LIMITED_INFORMATION), false, DWORD(id)) else { return nil }
        defer { CloseHandle(handle) }
        var made = FILETIME(), ended = FILETIME(), kernel = FILETIME(), user = FILETIME()
        guard GetProcessTimes(handle, &made, &ended, &kernel, &user) else { return nil }
        var name = [WCHAR](repeating: 0, count: 32_768), size = DWORD(name.count)
        let path = QueryFullProcessImageNameW(handle, 0, &name, &size) ? String(decoding: name[..<Int(size)], as: UTF16.self).replacingOccurrences(of: "\\", with: "/") : nil
        return .init(id: id, parent: parent(of: id), start: String(UInt64(made.dwHighDateTime) << 32 | UInt64(made.dwLowDateTime)), path: path)
    }
    private static func parent(of id: Int32) -> Int32 {
        guard let all = CreateToolhelp32Snapshot(DWORD(TH32CS_SNAPPROCESS), 0), all != INVALID_HANDLE_VALUE else { return 0 }
        defer { CloseHandle(all) }
        var entry = PROCESSENTRY32W()
        entry.dwSize = DWORD(MemoryLayout<PROCESSENTRY32W>.size)
        var more = Process32FirstW(all, &entry)
        while more {
            if entry.th32ProcessID == DWORD(id) { return Int32(bitPattern: entry.th32ParentProcessID) }
            more = Process32NextW(all, &entry)
        }
        return 0
    }
    #else
    static func peer(of fd: Int32) -> Int32? { PeerCredentials(fd).flatMap { $0.uid == getuid() ? $0.pid : nil } }
    /// The program as it runs, whatever has its name since.
    static func file(of pid: Int32, at path: String) -> String { "/proc/\(pid)/exe" }

    static func process(_ id: Int32) -> MCPProcessChain.Process? {
        guard id > 0, let stat = try? String(contentsOfFile: "/proc/\(id)/stat", encoding: .utf8),
              let (parent, start) = MCPProcessChain.stat(stat) else { return nil }
        var name = [CChar](repeating: 0, count: Int(PATH_MAX) + 1)
        let length = readlink("/proc/\(id)/exe", &name, Int(PATH_MAX))
        let path = length > 0 ? String(decoding: name[..<length].map { UInt8(bitPattern: $0) }, as: UTF8.self) : nil
        let line = FileManager.default.contents(atPath: "/proc/\(id)/cmdline") ?? Data()
        return .init(id: id, parent: parent, start: start, path: path, arguments: line.split(separator: 0).map { String(decoding: $0, as: UTF8.self) })
    }
    #endif
}
#endif
