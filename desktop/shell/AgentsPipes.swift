#if os(Windows)
import CraCore
import Dispatch
import Foundation
import WinSDK

// The agents' transport on Windows: a named pipe in place of the Mac's Unix socket, under the calls Services/MCPServer.swift,
// MCPClientChannel.swift and MCPConnection.swift make of one. Only this person's own programs on this computer reach it
// (MCPPipeName.access, PIPE_REJECT_REMOTE_CLIENTS), and each end looks at who has the other.

/// This program's person, by their SID.
private enum Person {
    static let sid: String? = of(GetCurrentProcess())

    static func of(_ process: HANDLE?) -> String? {
        var token: HANDLE?
        guard OpenProcessToken(process, DWORD(TOKEN_QUERY), &token) else { return nil }
        defer { CloseHandle(token) }
        var size: DWORD = 0
        GetTokenInformation(token, TokenUser, nil, 0, &size)
        guard size > 0 else { return nil }
        let held = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: 16)
        defer { held.deallocate() }
        guard GetTokenInformation(token, TokenUser, held, size, &size) else { return nil }
        var text: LPWSTR?
        guard ConvertSidToStringSidW(held.assumingMemoryBound(to: TOKEN_USER.self).pointee.User.Sid, &text), let text else { return nil }
        defer { LocalFree(text) }
        return String(decodingCString: text, as: UTF16.self)
    }
    static func of(pid: DWORD) -> String? {
        guard pid > 0, let process = OpenProcess(DWORD(PROCESS_QUERY_LIMITED_INFORMATION), false, pid) else { return nil }
        defer { CloseHandle(process) }
        return of(process)
    }
}

/// One end of a connection, read and written by threads of its own.
final class AgentPipe: @unchecked Sendable {
    let handle: HANDLE
    private let server: Bool
    private let moved = NSCondition()
    private var came = Data(), goes: [Data] = [], over = false, broken = false, closing = false, threads = 2
    private let stop = CreateEventW(nil, true, false, nil)
    private var readable: (@Sendable () -> Void)?
    var limit: TimeInterval?
    /// The server reads on the main thread, as from its sockets with O_NONBLOCK; the helper waits for each answer.
    private var waits: Bool { !server }

    init(_ handle: HANDLE, server: Bool) {
        (self.handle, self.server) = (handle, server)
        Thread.detachNewThread { [self] in reads() }
        Thread.detachNewThread { [self] in writes() }
    }

    /// What `begin` starts, once it is done; nil: it failed, or the pipe is being closed.
    private func finish(within time: DWORD = INFINITE, _ begin: (UnsafeMutablePointer<OVERLAPPED>) -> Bool) -> Int? {
        var work = OVERLAPPED()
        work.hEvent = CreateEventW(nil, true, false, nil)
        defer { CloseHandle(work.hEvent) }
        var count: DWORD = 0
        if !begin(&work) {
            guard GetLastError() == DWORD(ERROR_IO_PENDING) else { return nil }
            var both: [HANDLE?] = [work.hEvent, stop]
            if WaitForMultipleObjects(2, &both, false, time) != WAIT_OBJECT_0 {
                CancelIoEx(handle, &work)
                _ = GetOverlappedResult(handle, &work, &count, true)
                return nil
            }
        }
        return GetOverlappedResult(handle, &work, &count, true) ? Int(count) : nil
    }

    private func reads() {
        let room = 16_384, bytes = UnsafeMutableRawPointer.allocate(byteCount: room, alignment: 16)
        defer { bytes.deallocate() }
        while let count = finish({ ReadFile(handle, bytes, DWORD(room), nil, $0) }), count > 0 {
            let part = Data(bytes: bytes, count: count), end = part.firstIndex(of: MCPPipeName.end)
            tell { came.append(end.map { part[..<$0] } ?? part); if end != nil { over = true } }
            // The other end may listen still.
            if end != nil { break }
        }
        // It is watched on, for a pipe that breaks after its end was said.
        if moved.withLock({ over }) { _ = finish { ReadFile(handle, bytes, 1, nil, $0) } }
        tell { over = true; broken = true }
        ended()
    }

    private func writes() {
        while true {
            moved.lock()
            while goes.isEmpty, !closing, !broken { moved.wait() }
            guard !goes.isEmpty, !broken else { moved.unlock(); break }
            let next = goes.removeFirst(), last = closing
            moved.unlock()
            let sent = next.withUnsafeBytes { bytes in finish(within: last ? 5000 : INFINITE) { WriteFile(handle, bytes.baseAddress, DWORD(bytes.count), nil, $0) } }
            guard sent == next.count else {
                tell { broken = true }
                break
            }
        }
        // What was written is read before the pipe goes.
        if server, moved.withLock({ closing && !broken }) { FlushFileBuffers(handle) }
        SetEvent(stop)
        ended()
    }

    /// Both threads are done with it.
    private func ended() {
        moved.lock()
        threads -= 1
        let last = threads == 0
        moved.unlock()
        guard last else { return }
        moved.lock()
        while !closing { moved.wait() }
        moved.unlock()
        if server { DisconnectNamedPipe(handle) }
        CloseHandle(handle)
        CloseHandle(stop)
    }

    private func tell(_ change: () -> Void) {
        moved.lock()
        change()
        let run = readable
        moved.broadcast()
        moved.unlock()
        run?()
    }

    // MARK: As a socket's calls

    /// As `read`: 0 at the end, -1 with errno's EAGAIN when nothing came yet.
    func read(_ to: UnsafeMutableRawPointer, _ most: Int, keep: Bool = false, waiting: Bool? = nil) -> Int {
        moved.lock()
        defer { moved.unlock() }
        let until = limit.map { Date().addingTimeInterval($0) }
        while came.isEmpty, !over {
            guard waiting ?? waits else { _ = _set_errno(EAGAIN); return -1 }
            if let until { if !moved.wait(until: until) { _ = _set_errno(EAGAIN); return -1 } } else { moved.wait() }
        }
        let count = min(most, came.count)
        came.prefix(count).withUnsafeBytes { if let from = $0.baseAddress { to.copyMemory(from: from, byteCount: count) } }
        if !keep { came = Data(came.dropFirst(count)) }
        return count
    }
    func write(_ data: Data) -> Int {
        moved.lock()
        defer { moved.unlock() }
        guard !broken, !closing else { _ = _set_errno(EPIPE); return -1 }
        goes.append(data)
        moved.broadcast()
        return data.count
    }
    /// Nothing more comes from here; `both`: nor is anything listened to.
    func shut(both: Bool) {
        tell {
            if !broken, !closing { goes.append(Data([MCPPipeName.end])) }
            if both { over = true; came = Data() }
        }
    }
    func close() {
        tell { closing = true; readable = nil }
    }
    var hasSomething: Bool { moved.withLock { !came.isEmpty || over } }
    func watch(_ then: (@Sendable () -> Void)?) { moved.withLock { readable = then } }
}

/// The server's end: a new pipe waits as each is taken.
final class AgentPipeServer: @unchecked Sendable {
    private let name: String, access: String
    private let lock = NSLock()
    private var taken: [HANDLE] = [], waiting: HANDLE?
    private let stop = CreateEventW(nil, true, false, nil)
    private var arrived: (@Sendable () -> Void)?

    /// Nil: another program has the name.
    init?(name: String, person: String) {
        (self.name, access) = (name, MCPPipeName.access(user: person))
        guard let first = make(first: true) else { return nil }
        waiting = first
    }
    private func make(first: Bool) -> HANDLE? {
        var rights: PSECURITY_DESCRIPTOR?
        guard access.withCString(encodedAs: UTF16.self, { ConvertStringSecurityDescriptorToSecurityDescriptorW($0, DWORD(SDDL_REVISION_1), &rights, nil) }) else { return nil }
        defer { LocalFree(rights) }
        var attributes = SECURITY_ATTRIBUTES(nLength: DWORD(MemoryLayout<SECURITY_ATTRIBUTES>.size), lpSecurityDescriptor: rights, bInheritHandle: false)
        let mode = DWORD(PIPE_ACCESS_DUPLEX) | DWORD(FILE_FLAG_OVERLAPPED) | (first ? DWORD(FILE_FLAG_FIRST_PIPE_INSTANCE) : 0)
        let kind = DWORD(PIPE_TYPE_BYTE) | DWORD(PIPE_READMODE_BYTE) | DWORD(PIPE_WAIT) | DWORD(PIPE_REJECT_REMOTE_CLIENTS)
        let made = name.withCString(encodedAs: UTF16.self) { CreateNamedPipeW($0, mode, kind, DWORD(PIPE_UNLIMITED_INSTANCES), 65_536, 65_536, 0, &attributes) }
        return made == INVALID_HANDLE_VALUE ? nil : made
    }

    func start(_ arrived: @escaping @Sendable () -> Void) {
        self.arrived = arrived
        Thread.detachNewThread { [self] in listens() }
    }
    private func listens() {
        while let pipe = waiting {
            var work = OVERLAPPED()
            work.hEvent = CreateEventW(nil, true, false, nil)
            defer { CloseHandle(work.hEvent) }
            if !ConnectNamedPipe(pipe, &work), GetLastError() != DWORD(ERROR_PIPE_CONNECTED) {
                var both: [HANDLE?] = [stop, work.hEvent], count: DWORD = 0
                guard GetLastError() == DWORD(ERROR_IO_PENDING), WaitForMultipleObjects(2, &both, false, INFINITE) == WAIT_OBJECT_0 + 1,
                      GetOverlappedResult(pipe, &work, &count, true) else {
                    CancelIoEx(pipe, &work)
                    _ = GetOverlappedResult(pipe, &work, &count, true)
                    CloseHandle(pipe)
                    waiting = nil
                    break
                }
            }
            if WaitForSingleObject(stop, 0) == WAIT_OBJECT_0 {
                CloseHandle(pipe)
                waiting = nil
                break
            }
            // Before this one is told of, so that the name is never without one that waits.
            waiting = make(first: false)
            lock.withLock { taken.append(pipe) }
            arrived?()
        }
        CloseHandle(stop)
    }
    func take() -> HANDLE? { lock.withLock { taken.isEmpty ? nil : taken.removeFirst() } }
    func close() {
        for left in lock.withLock({ () -> [HANDLE] in defer { taken = [] }; return taken }) { CloseHandle(left) }
        SetEvent(stop)
    }
}

/// Both by a number, as sockets are.
enum AgentPipes {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var pipes: [Int32: AgentPipe] = [:], servers: [Int32: AgentPipeServer] = [:], last: Int32 = 1 << 29

    static func add(_ pipe: AgentPipe) -> Int32 { lock.withLock { last += 1; pipes[last] = pipe; return last } }
    static func add(_ server: AgentPipeServer) -> Int32 { lock.withLock { last += 1; servers[last] = server; return last } }
    static func pipe(_ fd: Int32) -> AgentPipe? { fd > 1 << 29 ? lock.withLock { pipes[fd] } : nil }
    static func server(_ fd: Int32) -> AgentPipeServer? { fd > 1 << 29 ? lock.withLock { servers[fd] } : nil }
    static func close(_ fd: Int32) -> Bool {
        guard fd > 1 << 29 else { return false }
        let (pipe, server) = lock.withLock { (pipes.removeValue(forKey: fd), servers.removeValue(forKey: fd)) }
        pipe?.close()
        server?.close()
        return pipe != nil || server != nil
    }
    /// The program at the other end of one of the server's.
    static func peer(_ fd: Int32) -> Int32? {
        var id: ULONG = 0
        guard let pipe = pipe(fd), GetNamedPipeClientProcessId(pipe.handle, &id), id > 0 else { return nil }
        return Int32(bitPattern: UInt32(id))
    }
    static func name(_ path: String) -> String? { Person.sid.map { MCPPipeName.name(socketPath: path, user: $0) } }

    static func listen(_ path: String) throws -> Int32 {
        guard let person = Person.sid, let name = name(path) else { throw POSIXError(.EACCES) }
        guard let server = AgentPipeServer(name: name, person: person) else { throw POSIXError(.EADDRINUSE) }
        return add(server)
    }
    static func connect(_ path: String) throws -> Int32 {
        guard let person = Person.sid, let name = name(path) else { throw POSIXError(.EACCES) }
        for _ in 0..<20 {
            // The server may know who this is, and do nothing in their name.
            let flags = DWORD(FILE_FLAG_OVERLAPPED) | DWORD(SECURITY_SQOS_PRESENT) | DWORD(1 << 16) /* SECURITY_IDENTIFICATION */
            let handle = name.withCString(encodedAs: UTF16.self) { CreateFileW($0, DWORD(GENERIC_READ) | DWORD(bitPattern: GENERIC_WRITE), 0, nil, DWORD(OPEN_EXISTING), flags, nil) }
            if let handle, handle != INVALID_HANDLE_VALUE {
                // Another account's program can have taken the name first.
                var id: ULONG = 0
                guard GetNamedPipeServerProcessId(handle, &id), Person.of(pid: DWORD(id)) == person else {
                    CloseHandle(handle)
                    throw POSIXError(.EACCES)
                }
                return add(AgentPipe(handle, server: false))
            }
            switch GetLastError() {
            case DWORD(ERROR_FILE_NOT_FOUND): throw POSIXError(.ENOENT)
            case DWORD(ERROR_PIPE_BUSY): _ = name.withCString(encodedAs: UTF16.self) { WaitNamedPipeW($0, 200) }
            default: throw POSIXError(.EACCES)
            }
        }
        throw POSIXError(.EBUSY)
    }
}

/// Services/MCPListener.swift's.
final class MCPListener {
    private let path: String
    private var fd: Int32 = -1
    init(path: String) throws { self.path = path }
    func bind() throws -> Int32 {
        fd = try AgentPipes.listen(path)
        return fd
    }
    /// The server's source closes it.
    func stop() {}
}

extension MCPConnection {
    /// The other end hasn't said it is done.
    static func peerIsOpen(_ fd: Int32) -> Bool {
        var byte: UInt8 = 0
        guard let pipe = AgentPipes.pipe(fd) else { return false }
        let count = pipe.read(&byte, 1, keep: true, waiting: false)
        return count > 0 || count < 0 && errno == EAGAIN
    }
    static func connectSocket(_ path: String) throws -> Int32 { try AgentPipes.connect(path) }

    static func listenerProcess(_ fd: Int32) -> pid_t? {
        var id: ULONG = 0
        guard let pipe = AgentPipes.pipe(fd), GetNamedPipeServerProcessId(pipe.handle, &id), id > 0 else { return nil }
        return Int32(bitPattern: UInt32(id))
    }
    static func processRuns(_ pid: pid_t) -> Bool {
        guard let process = OpenProcess(DWORD(PROCESS_QUERY_LIMITED_INFORMATION), false, DWORD(bitPattern: pid)) else {
            return GetLastError() != DWORD(ERROR_INVALID_PARAMETER)  // no process has that number
        }
        defer { CloseHandle(process) }
        var code: DWORD = 0
        return !GetExitCodeProcess(process, &code) || code == 259  // STILL_ACTIVE
    }
    /// A pipe is no file: its name, while one has it.
    static func socketMark(_ path: String) -> String? { probe(path) == .socketPresent ? path : nil }

    fileprivate static func probe(_ path: String) -> MCPCommandLine.Doctor.Probe {
        guard let name = AgentPipes.name(path) else { return .permissionDenied("Windows didn't say who is signed in.") }
        // Asking whether one waits connects to none.
        if name.withCString(encodedAs: UTF16.self, { WaitNamedPipeW($0, 1) }) { return .socketPresent }
        return GetLastError() == DWORD(ERROR_FILE_NOT_FOUND) ? .missing : .socketPresent
    }
    static func passiveProbe(path: String) -> MCPCommandLine.Doctor.Probe { probe(path) }
}

// MARK: The calls themselves

/// Those of a socket that Windows' Foundation leaves out.
extension POSIXErrorCode {
    static var ECONNRESET: POSIXErrorCode { .EPIPE }
    static var EADDRINUSE: POSIXErrorCode { .EBUSY }
}
struct timeval { var tv_sec: Int32, tv_usec: Int32 }
typealias uid_t = UInt32
typealias gid_t = UInt32
typealias mode_t = UInt32
typealias socklen_t = Int32
typealias useconds_t = UInt32
typealias pid_t = Int32

let STDIN_FILENO: Int32 = 0, STDOUT_FILENO: Int32 = 1, STDERR_FILENO: Int32 = 2
let SHUT_WR: Int32 = 1, SHUT_RDWR: Int32 = 2, SOL_SOCKET: Int32 = 0xffff, SO_NOSIGPIPE: Int32 = -1, SO_RCVTIMEO: Int32 = 0x1006
let F_SETFD: Int32 = 2, F_GETFL: Int32 = 3, F_SETFL: Int32 = 4, FD_CLOEXEC: Int32 = 1, O_NONBLOCK: Int32 = 1 << 28
let EWOULDBLOCK = EAGAIN

func accept(_ fd: Int32, _ address: UnsafeMutableRawPointer?, _ length: UnsafeMutableRawPointer?) -> Int32 {
    guard let handle = AgentPipes.server(fd)?.take() else { _ = _set_errno(EAGAIN); return -1 }
    return AgentPipes.add(AgentPipe(handle, server: true))
}
func fcntl(_ fd: Int32, _ command: Int32) -> Int32 { 0 }
@discardableResult func shutdown(_ fd: Int32, _ how: Int32) -> Int32 {
    guard let pipe = AgentPipes.pipe(fd) else { return -1 }
    pipe.shut(both: how == SHUT_RDWR)
    return 0
}
@discardableResult func setsockopt<T>(_ fd: Int32, _ level: Int32, _ name: Int32, _ value: UnsafePointer<T>, _ length: socklen_t) -> Int32 {
    if name == SO_RCVTIMEO, T.self == timeval.self {
        value.withMemoryRebound(to: timeval.self, capacity: 1) { AgentPipes.pipe(fd)?.limit = TimeInterval($0.pointee.tv_sec) + TimeInterval($0.pointee.tv_usec) / 1_000_000 }
    }
    return 0
}
/// The person whose program is at the other end, as `getuid` numbers this one.
func getpeereid(_ fd: Int32, _ uid: inout uid_t, _ gid: inout gid_t) -> Int32 {
    guard let pipe = AgentPipes.pipe(fd) else { return -1 }
    var id: ULONG = 0
    var flags: DWORD = 0
    guard GetNamedPipeInfo(pipe.handle, &flags, nil, nil, nil) else { return -1 }
    let told = flags & DWORD(PIPE_SERVER_END) != 0 ? GetNamedPipeClientProcessId(pipe.handle, &id) : GetNamedPipeServerProcessId(pipe.handle, &id)
    guard told, let its = Person.of(pid: DWORD(id)) else { return -1 }
    (uid, gid) = (its == Person.sid ? getuid() : ~getuid(), 0)
    return 0
}
func usleep(_ time: useconds_t) { Sleep(DWORD(time / 1000)) }

/// Told on the main queue as something comes, as Dispatch's own of a socket.
final class AgentPipeSource: DispatchSourceRead, DispatchSourceWrite, @unchecked Sendable {
    private let fd: Int32, writes: Bool
    private var event: () -> Void = {}, ends: () -> Void = {}
    private var held = true, cancelled = false, queued = false
    private let lock = NSLock()
    init(_ fd: Int32, writes: Bool) { (self.fd, self.writes) = (fd, writes) }

    func setEventHandler(handler: @escaping () -> Void) { event = handler }
    func setCancelHandler(handler: @escaping () -> Void) { ends = handler }
    func resume() {
        lock.withLock { held = false }
        if let server = AgentPipes.server(fd) { server.start { [weak self] in self?.poke() } }
        AgentPipes.pipe(fd)?.watch { [weak self] in self?.poke() }
        // A write is taken whole and at once: there is always room.
        if writes || AgentPipes.pipe(fd)?.hasSomething == true { poke() }
    }
    func suspend() { lock.withLock { held = true } }
    func cancel() {
        AgentPipes.pipe(fd)?.watch(nil)
        guard lock.withLock({ defer { cancelled = true }; return !cancelled }) else { return }
        DispatchQueue.main.async { [self] in ends(); (event, ends) = ({}, {}) }
    }
    private func poke() {
        guard lock.withLock({ defer { queued = true }; return !queued }) else { return }
        DispatchQueue.main.async { [self] in
            let runs = lock.withLock { queued = false; return !held && !cancelled }
            if runs { event() }
        }
    }
}
/// Dispatch's names, for what is used of them.
protocol DispatchSourceRead: AnyObject {
    func setEventHandler(handler: @escaping () -> Void)
    func setCancelHandler(handler: @escaping () -> Void)
    func resume()
    func suspend()
    func cancel()
}
protocol DispatchSourceWrite: DispatchSourceRead {}

extension DispatchSource {
    class func makeReadSource(fileDescriptor: Int32, queue: DispatchQueue) -> DispatchSourceRead { AgentPipeSource(fileDescriptor, writes: false) }
    class func makeWriteSource(fileDescriptor: Int32, queue: DispatchQueue) -> DispatchSourceWrite { AgentPipeSource(fileDescriptor, writes: true) }
}
#endif
