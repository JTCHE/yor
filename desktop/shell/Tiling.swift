#if os(Linux)
import CraCore
import Foundation
import Glibc

/// Asks Sway, i3 or Hyprland to float Yor's small windows (DesktopTiling), over the socket each has for its person's programs.
/// Everything here blocks, on a thread and a queue of its own; the Little Windows' places are asked of the main actor.
final class Tiling: @unchecked Sendable {
    let manager: DesktopTiling.Manager
    private let queue = DispatchQueue(label: "tiling")
    /// On the queue alone: the window in front and the one before it, by the desktop's number.
    private var front: String?
    /// The Little Window a desktop's window is, and what it asked for.
    private var littles: [UUID: DesktopTiling.Window] = [:]
    /// Where a window last goes: an earlier wish for it is given up.
    private var wanted: [String: CGRect] = [:]

    private init(_ manager: DesktopTiling.Manager) { self.manager = manager }

    /// nil: the windows float here, or nothing can be asked.
    static func start(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> (names: Bool, tiling: Tiling?) {
        guard let manager = DesktopTiling.manager(environment) else { return (false, nil) }
        guard manager != .other else { return (true, nil) }
        let tiling = Tiling(manager)
        tiling.queue.async { tiling.rule() }
        let thread = Thread { tiling.watch() }
        thread.name = "tiling"
        thread.start()
        return (true, tiling)
    }

    // MARK: Sockets

    private static func connect(_ path: String) -> FileHandle? {
        let fd = Glibc.socket(AF_UNIX, Int32(SOCK_STREAM.rawValue) | Int32(SOCK_CLOEXEC.rawValue), 0)
        guard fd >= 0 else { return nil }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let fits = withUnsafeMutableBytes(of: &address.sun_path) { to in
            guard path.utf8.count < to.count else { return false }
            to.copyBytes(from: path.utf8)
            return true
        }
        let joined = fits && withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Glibc.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        } == 0
        guard joined else { close(fd); return nil }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }
    /// A desktop that has stopped answering holds nobody up for good.
    private static func limit(_ socket: FileHandle) {
        var wait = timeval(tv_sec: 2, tv_usec: 0)
        for option in [SO_RCVTIMEO, SO_SNDTIMEO] { _ = Glibc.setsockopt(socket.fileDescriptor, SOL_SOCKET, option, &wait, socklen_t(MemoryLayout<timeval>.size)) }
    }
    private static func send(_ data: Data, to socket: FileHandle) -> Bool {
        data.withUnsafeBytes { all in
            var at = 0
            while at < all.count {
                let n = Glibc.send(socket.fileDescriptor, all.baseAddress! + at, all.count - at, Int32(MSG_NOSIGNAL))
                guard n > 0 else { return false }
                at += n
            }
            return true
        }
    }
    /// What has come, without waiting for more (FileHandle would).
    private static func some(from socket: FileHandle) -> Data? {
        var bytes = [UInt8](repeating: 0, count: 4096)
        let n = Glibc.recv(socket.fileDescriptor, &bytes, bytes.count, 0)
        return n > 0 ? Data(bytes[..<n]) : nil
    }
    private static func read(_ count: Int, from socket: FileHandle) -> Data? {
        var data = Data()
        while data.count < count {
            guard let more = try? socket.read(upToCount: count - data.count), !more.isEmpty else { return nil }
            data += more
        }
        return data
    }
    private static func message(from socket: FileHandle) -> (kind: UInt32, data: Data)? {
        guard let head = read(DesktopTiling.headLength, from: socket).flatMap(DesktopTiling.head), let data = read(head.length, from: socket) else { return nil }
        return (head.kind, data)
    }

    private func ask(sway kind: UInt32, _ text: String = "") -> Data? {
        guard case .sway(let path) = manager.asSway, let socket = Self.connect(path) else { return nil }
        Self.limit(socket)
        return Self.send(DesktopTiling.message(kind, text), to: socket) ? Self.message(from: socket)?.data : nil
    }
    private func ask(hyprland text: String) -> Data? {
        guard case .hyprland(let folder) = manager, let socket = Self.connect("\(folder)/.socket.sock") else { return nil }
        Self.limit(socket)
        return Self.send(Data(text.utf8), to: socket) ? try? socket.readToEnd() : nil
    }
    @discardableResult private func run(_ command: String) -> Bool {
        if case .hyprland = manager { return ask(hyprland: command).map { String(decoding: $0, as: UTF8.self).hasPrefix("ok") } ?? false }
        return ask(sway: 0, command).map { !String(decoding: $0, as: UTF8.self).contains("\"success\":false") && !String(decoding: $0, as: UTF8.self).contains("\"success\": false") } ?? false
    }

    // MARK: On the queue

    private func rule() {
        let taken = DesktopTiling.rules(manager).map { run($0) }
        if case .hyprland = manager, taken.contains(false) { DesktopTiling.olderRules.forEach { run($0) } }
        if case .hyprland = manager { return }
        front = front ?? ask(sway: 4).flatMap(DesktopTiling.focused(sway:))
    }
    private var area: CGRect? {
        if case .hyprland = manager { return ask(hyprland: "j/monitors").flatMap(DesktopTiling.area(hyprland:)) }
        return ask(sway: 1).flatMap(DesktopTiling.area(sway:))
    }
    private func frame(of id: String) -> CGRect? {
        if case .hyprland = manager { return ask(hyprland: "j/clients").flatMap { DesktopTiling.windows(hyprland: $0).first { $0.window.id == id }?.frame } }
        return ask(sway: 4).flatMap { DesktopTiling.frame(of: id, sway: $0) }
    }

    /// Asked again while the window answers an older size, for a second and a half at most.
    private func put(_ window: DesktopTiling.Window, at frame: CGRect, arrives: Bool) {
        wanted[window.id] = frame
        for (ask, older) in DesktopTiling.place(window, at: frame, arrives: arrives, manager) where !run(ask) { if let older { run(older) } }
        for wait in [0.06, 0.15, 0.35, 0.7, 1.5] {
            queue.asyncAfter(deadline: .now() + wait) { [self] in
                guard wanted[window.id] == frame, let now = self.frame(of: window.id) else { return }
                if !DesktopTiling.isThere(now, frame) {
                    for (ask, older) in DesktopTiling.place(window, at: frame, arrives: false, manager) where !run(ask) { if let older { run(older) } }
                }
                if wait == 1.5 { wanted[window.id] = nil }
            }
        }
    }

    private func opened(_ window: DesktopTiling.Window) {
        // Another Yor, with a folder of its own, sees to its own.
        if let pid = window.pid, pid != Int(getpid()) { return }
        guard let area else { return }
        switch window.kind {
        case .picture:
            let before = front
            put(window, at: DesktopTiling.picture(window.natural, in: area), arrives: true)
            // i3 has no rule against it.
            if case .i3 = manager, let before, before != window.id { run(DesktopTiling.focus(before)) }
        case .settings: put(window, at: DesktopTiling.settings(window.natural, in: area), arrives: true)
        case .little:
            Task { @MainActor in
                guard let (id, frame) = Shared.running?.tiled(area) else { return }
                self.queue.async {
                    self.littles[id] = window
                    self.put(window, at: frame, arrives: true)
                }
            }
        }
    }
    /// A Little Window goes elsewhere: its card has grown.
    func move(_ id: UUID, to frame: CGRect) { queue.async { if let window = self.littles[id] { self.put(window, at: frame, arrives: false) } } }
    func gone(_ id: UUID) { queue.async { self.littles[id] = nil } }

    // MARK: What the desktop tells

    private func watch() {
        if case .hyprland(let folder) = manager {
            guard let socket = Self.connect("\(folder)/.socket2.sock") else { return }
            var rest = Data()
            while let more = Self.some(from: socket) {
                rest += more
                while let end = rest.firstIndex(of: 10) {
                    let line = String(decoding: rest[rest.startIndex ..< end], as: UTF8.self)
                    rest = Data(rest[(end + 1)...])
                    if line.hasPrefix("configreloaded") { queue.async { self.rule() } }
                    guard let told = DesktopTiling.event(hyprland: line) else { continue }
                    queue.async {
                        guard let all = self.ask(hyprland: "j/clients") else { return }
                        if let found = DesktopTiling.windows(hyprland: all).first(where: { $0.window.id == told.opened }) { self.opened(found.window) }
                    }
                }
            }
            return
        }
        guard case .sway(let path) = manager.asSway, let socket = Self.connect(path),
              Self.send(DesktopTiling.message(2, #"["window","workspace"]"#), to: socket) else { return }
        while let told = Self.message(from: socket) {
            guard let event = DesktopTiling.event(sway: told.kind, told.data) else { continue }
            queue.async {
                switch event {
                case .opened(let window): self.opened(window)
                case .focused(let id): self.front = id
                case .closed(let id): self.wanted[id] = nil
                case .reloaded: self.rule()
                }
            }
        }
    }
}

private extension DesktopTiling.Manager {
    /// i3 speaks as Sway does.
    var asSway: Self { if case .i3(let path) = self { .sway(path) } else { self } }
}

extension Shared {
    /// Once, before the first window: the engine names the small ones as they are made.
    func startTiling() {
        let (names, tiling) = Tiling.start()
        (self.tiles, self.tiling) = (names, tiling)
        if names { tellEngine("smallWindowNames") }
    }

    /// The Little Window that has just come to the screen, the oldest without a place, and where it goes.
    func tiled(_ area: CGRect) -> (UUID, CGRect)? {
        guard let shell = littles.filter({ $0.tiledIn == nil }).min(by: { $0.littleOrder < $1.littleOrder }), let little = shell.little else { return nil }
        let frame = little.place(size: DesktopLittle.size(saved: store.prefs.littleWindowSize), screen: area, others: littles.count - 1)
        (shell.tiledIn, shell.tiledAt, shell.tiledSince, shell.littleMade) = (area, frame, Date(), frame.size)
        return (shell.window, frame)
    }
}
#endif
