#if os(Linux)
import Foundation
import Glibc

// What the agents' transport (Services/MCPListener, MCPClientChannel and MCPConnection.swift, unchanged) calls of macOS's
// sockets, on Linux's.

extension Darwin {
    static func socket(_ domain: Int32, _ type: __socket_type, _ kind: Int32) -> Int32 { Glibc.socket(domain, Int32(type.rawValue), kind) }
    @discardableResult static func close(_ fd: Int32) -> Int32 { Glibc.close(fd) }
    static func bind(_ fd: Int32, _ address: UnsafePointer<sockaddr>, _ length: socklen_t) -> Int32 { Glibc.bind(fd, address, length) }
}

extension sockaddr_un {
    /// macOS's addresses hold their own length.
    var sun_len: UInt8 { get { 0 } set {} }
}

/// macOS has a socket say no SIGPIPE; here each write asks for it (Darwin.write), so there is nothing to set.
let SO_NOSIGPIPE: Int32 = -1
func setsockopt(_ fd: Int32, _ level: Int32, _ name: Int32, _ value: UnsafeRawPointer?, _ length: socklen_t) -> Int32 {
    name == SO_NOSIGPIPE ? 0 : Glibc.setsockopt(fd, level, name, value, length)
}

// Glibc's are of other types.
let SHUT_WR: Int32 = 1, SHUT_RDWR: Int32 = 2, MSG_PEEK: Int32 = 2, MSG_DONTWAIT: Int32 = 0x40

/// Who is at the other end, as the kernel noted it when the two were connected.
struct PeerCredentials {
    let pid: pid_t, uid: uid_t, gid: gid_t
    init?(_ fd: Int32) {
        var held = (Int32(0), UInt32.max, UInt32.max), size = socklen_t(MemoryLayout<(Int32, UInt32, UInt32)>.size)
        guard getsockopt(fd, SOL_SOCKET, SO_PEERCRED, &held, &size) == 0, size == 12, held.0 > 0 else { return nil }
        (pid, uid, gid) = held
    }
}
func getpeereid(_ fd: Int32, _ uid: inout uid_t, _ gid: inout gid_t) -> Int32 {
    guard let peer = PeerCredentials(fd) else { return -1 }
    (uid, gid) = (peer.uid, peer.gid)
    return 0
}

extension MCPConnection {
    /// As the kernel noted it when that program began to listen.
    static func listenerProcess(_ fd: Int32) -> pid_t? { PeerCredentials(fd)?.pid }
    /// One that has ended and only waits for its parent has no program any more.
    static func processRuns(_ pid: pid_t) -> Bool {
        var name = [CChar](repeating: 0, count: 1)
        return readlink("/proc/\(pid)/exe", &name, 1) >= 0 || errno != ENOENT
    }
}

extension stat { var st_mtimespec: timespec { st_mtim } }
#endif
