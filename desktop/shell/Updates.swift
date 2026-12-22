#if !canImport(Darwin)
import CraCore
import Foundation
import Observation
import Signature
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if os(Windows)
import WinSDK
#endif

/// Updates from GitHub's releases (docs/desktop-updates.md), one for every window: what SoftwareUpdater is on the Mac. What is
/// decided is DesktopUpdate's.
@MainActor
@Observable
final class Updates {
    /// A test's releases, on this computer only, and what it says this Cra is (CRA_UPDATE_TEST).
    private struct Test: Decodable { var feed: String; var key: String; var version: DesktopVersion; var install: DesktopUpdate.Install; var target: String }
    private struct Unreachable: Error {}

    /// nil: a build with no version, which never updates.
    let version: DesktopVersion?
    let install: DesktopUpdate.Install
    @ObservationIgnored private let source: DesktopUpdate.Source
    @ObservationIgnored private let key: Data?
    /// What is replaced: Cra's folder, or its AppImage.
    @ObservationIgnored private let target: String
    @ObservationIgnored private let file = JSONStore<DesktopUpdate.Record>("update.json")
    /// Cra restarted for an update: every window comes back.
    let restarted: Bool

    private(set) var phase = DesktopUpdate.Phase.idle
    private(set) var record: DesktopUpdate.Record
    /// The window that shows the updater's.
    private(set) var shownIn: UUID?
    private(set) var dismissed = false
    private(set) var updatedTo: DesktopVersion?
    @ObservationIgnored var told: UpdateNotice?
    /// The file that is ready, or the folder.
    @ObservationIgnored private var staged: String?
    @ObservationIgnored private var restarts = false
    @ObservationIgnored private var retryAt = Date.distantPast
    /// A download the network ended is looked for again before 8 hours.
    @ObservationIgnored private var again = false
    /// The check or download in force: an older one's end changes nothing.
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private var transfer: UpdateTransfer?

    private static var folder: String { AppPaths.supportDir.appendingPathComponent("Updates", isDirectory: true).path }

    init() {
        let files = FileManager.default, beside = Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let test = ProcessInfo.processInfo.environment["CRA_UPDATE_TEST"].flatMap { try? JSONDecoder().decode(Test.self, from: Data($0.utf8)) }
        var record = file.load(or: { .init() })
        if let test, let source = DesktopUpdate.Source(test: test.feed) {
            (self.source, key, version, install, target) = (source, DesktopUpdate.key(test.key), test.version, test.install, test.target)
        } else {
            source = .gitHub
            key = DesktopUpdate.key(updateKey)
            version = (try? String(contentsOf: beside.appendingPathComponent("version"), encoding: .utf8)).flatMap { DesktopVersion($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            let folder = beside.deletingLastPathComponent().path
            let image = ProcessInfo.processInfo.environment["APPIMAGE"].flatMap { path in
                // Another program's AppImage may have started this Cra, and left its name.
                ProcessInfo.processInfo.environment["APPDIR"].map { folder.hasPrefix($0 + "/") } == true && files.fileExists(atPath: path) ? path : nil
            }
            target = image ?? folder
            #if os(Windows)
            let windows = true, writable = true
            #else
            let windows = false, writable = files.isWritableFile(atPath: (target as NSString).deletingLastPathComponent)
            #endif
            install = .found(windows: windows, appImage: image != nil, marked: files.fileExists(atPath: "\(folder)/.cra-package"), uninstaller: files.fileExists(atPath: "\(folder)/uninstall.exe"),
                             script: files.fileExists(atPath: "\(folder)/install.sh"), writable: writable, keyed: key != nil)
        }
        guard let version else {
            (self.record, restarted) = (record, false)
            return
        }
        let start = record.starts(version)
        (self.record, restarted, updatedTo) = (record, start.restarted, start.updatedTo)
        file.save(record)
        try? files.removeItem(atPath: Self.folder)
        if let failed = start.failed {
            phase = .failed("Cra \(failed) couldn’t be installed. Quit Cra and try again, or install it yourself.", .init(version: failed, notes: []))
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(test == nil ? 10 : 0))
            while let self {
                if self.phase.readyVersion == nil, !self.phase.isBusy, self.again && self.record.mode != .off || self.record.isDue(now: Date()), Date() >= self.retryAt { await self.look(byHand: false) }
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    private func keep(_ change: (inout DesktopUpdate.Record) -> Void) {
        change(&record)
        file.save(record)
    }

    // MARK: What the windows show

    func window(in shell: UUID) -> DesktopUpdate.Window? {
        guard shownIn == shell, let version else { return nil }
        return DesktopUpdate.window(phase, version: version, install: install)
    }
    var banner: DesktopUpdate.Banner? { DesktopUpdate.banner(phase, dismissed: dismissed, updatedTo: updatedTo) }
    var notice: UpdateNotice? { .current(ready: phase.readyVersion, found: phase.foundVersion, dismissed: dismissed) }
    /// This version's own page.
    var notes: String { version.map(source.page) ?? "https://github.com/\(DesktopUpdate.repository)/releases" }
    var settings: DesktopSettings.Updates {
        .init(version: version, mode: record.mode, checked: DesktopUpdate.lastCheck(record.checked, updates: version != nil, now: Date()))
    }

    func set(_ mode: DesktopUpdate.Mode) {
        keep { $0.mode = mode }
        guard mode == .off else { return }
        // Nothing of it is installed later on.
        if phase.release != nil { drop(to: .idle) }
    }

    // MARK: What is asked of it

    /// Check for Updates…: the window at once, on what is there already or on a new check.
    func check(in shell: UUID) {
        guard version != nil else { return }
        shownIn = shell
        switch phase {
        case .found, .downloading, .preparing, .ready, .installing, .checking: break
        case .idle, .upToDate, .failed:
            phase = .checking
            Task { await look(byHand: true) }
        }
    }

    /// A press in its window or on its card; `open` shows a page.
    func run(_ action: DesktopUpdate.Action, in shell: Shell) -> Bool {
        let release = phase.release
        switch action {
        case .check: check(in: shell.window)
        case .download:
            guard case .found(let release) = phase, install != .package else { return false }
            Task { await download(release, byHand: true) }
        case .restart: return restart(from: shell)
        case .page:
            guard let version = release?.version else { return false }
            shownIn = nil
            shell.store.createTab(url: source.page(version))
        case .later:
            shownIn = nil
            switch phase {
            case .checking, .upToDate, .failed: drop(to: .idle)
            case .downloading(let release, _, _): drop(to: .found(release))
            default: break
            }
        case .dismiss:
            if notice == nil { updatedTo = nil } else { dismissed = true }
            if case .failed = phase { drop(to: .idle) }
        case .banner:
            switch phase {
            case .ready: return restart(from: shell)
            case .found, .failed: shownIn = shell.window
            default:
                guard let version = updatedTo else { return false }
                updatedTo = nil
                shell.store.createTab(url: source.page(version))
            }
        }
        return true
    }

    /// What is under way ends, and what was ready goes.
    private func drop(to next: DesktopUpdate.Phase) {
        turn += 1
        transfer?.cancel()
        (transfer, staged) = (nil, nil)
        phase = next
    }

    // MARK: Looking

    private func look(byHand: Bool) async {
        guard let version else { return }
        turn += 1
        let mine = turn
        let answer = try? await fetch(URL(string: source.list), limit: 8 << 20, kind: "application/vnd.github+json")
        guard mine == turn else { return }
        let found = answer.flatMap { answer in answer.status == 200 ? Result { try DesktopUpdate.newest(in: answer.data, above: version) } : nil }
        guard case .success(let release)? = found else {
            retryAt = Date().addingTimeInterval(DesktopUpdate.retryInterval)
            if byHand { phase = .failed("Cra couldn’t reach GitHub to look for updates. Try again later.", nil) }
            return
        }
        keep { $0.checked = Date() }
        again = false
        guard let release else {
            phase = byHand ? .upToDate : .idle
            return
        }
        if phase.release?.version != release.version { dismissed = false }
        if !byHand, record.downloads(release.version, install: install) { return await download(release, byHand: false) }
        // What went wrong with it was said.
        if !byHand, case .failed(_, let failed?) = phase, failed.version == release.version { return }
        phase = .found(release)
    }

    /// The signed list, then the file. By itself, a network that fails is only tried again later.
    private func download(_ release: DesktopUpdate.Release, byHand: Bool) async {
        guard let key, let name = install.file(release.version) else { return }
        turn += 1
        let mine = turn
        func fails(_ why: String) {
            guard mine == turn else { return }
            drop(to: .failed(why, release))
        }
        phase = .downloading(release, received: 0, expected: 0)
        do {
            let sums = try await fetch(source.file(DesktopUpdate.sums, of: release.version), limit: 1 << 20), signature = try await fetch(source.file(DesktopUpdate.signature, of: release.version), limit: 4096)
            guard mine == turn else { return }
            for answer in [sums, signature] where answer.status != 200 && answer.status != 404 { throw Unreachable() }
            let expected = try DesktopUpdate.expected(sums: sums.data, signature: sums.status == 200 && signature.status == 200 ? signature.data : nil, key: key, version: release.version, install: install,
                                                      verify: UpdateFiles.verify).get()
            let folder = Self.folder, path = "\(folder)/\(name)"
            try? FileManager.default.removeItem(atPath: folder)
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            guard let url = source.file(name, of: release.version) else { throw Unreachable() }
            let transfer = UpdateTransfer(to: path) { [weak self] received, expected in
                Task { @MainActor in
                    guard let self, mine == self.turn, case .downloading = self.phase else { return }
                    self.phase = .downloading(release, received: received, expected: expected)
                }
            }
            self.transfer = transfer
            guard await transfer.run(url) else { throw Unreachable() }
            guard mine == turn else { return }
            phase = .preparing(release)
            let install = install, version = release.version
            let ready = try await Task.detached { try UpdateFiles.prepare(path, expected: expected, version: version, install: install, in: folder) }.value
            guard mine == turn else { return }
            (self.transfer, staged) = (nil, ready)
            phase = .ready(release)
        } catch let refusal as DesktopUpdate.Refusal {
            fails(refusal.text)
        } catch let problem as UpdateFiles.Problem {
            fails(problem.text)
        } catch {
            guard mine == turn else { return }
            retryAt = Date().addingTimeInterval(DesktopUpdate.retryInterval)
            if byHand { return fails("The download didn’t finish. Try again later.") }
            again = true
            drop(to: .idle)
        }
    }

    private func fetch(_ url: URL?, limit: Int, kind: String? = nil) async throws -> (status: Int, data: Data) {
        guard let url else { throw Unreachable() }
        var request = UpdateTransfer.request(url)
        if let kind { request.setValue(kind, forHTTPHeaderField: "Accept") }
        return try await withCheckedThrowingContinuation { done in
            UpdateTransfer.small.dataTask(with: request) { data, response, _ in
                guard let status = (response as? HTTPURLResponse)?.statusCode, let data, data.count <= limit else { return done.resume(throwing: Unreachable()) }
                done.resume(returning: (status, data))
            }.resume()
        }
    }

    // MARK: Installing

    /// Install and Relaunch: Cra quits as by hand, and comes back.
    private func restart(from shell: Shell) -> Bool {
        guard case .ready(let release) = phase, staged != nil else { return false }
        let shared = shell.shared
        let go = { [weak self] in
            guard let self, case .ready = self.phase else { return }
            (self.restarts, self.phase) = (true, .installing(release))
            shared.tellEngine("quit")
            Task { [weak self] in
                // A page kept Cra open.
                try? await Task.sleep(for: .seconds(30))
                guard let self, case .installing = self.phase else { return }
                (self.restarts, self.phase, self.shownIn) = (false, .ready(release), nil)
            }
        }
        let running = (shared.downloads.live + shared.incognitoDownloads.live).contains { $0.running }
        guard let dialog = DesktopDialog.quit(QuitPrompt.on(source: .appMenu, downloadsRunning: running, warnBeforeQuitting: false)) else {
            go()
            return true
        }
        shownIn = nil
        return shell.ask(dialog) { n, _ in if n == 0 { go() } }
    }

    /// Cra ends, everything saved but this. What is ready goes in once the process has: a program of its own waits for it.
    func leaves() -> (() -> Void)? {
        defer { file.flush() }
        guard let staged, let release = phase.release else { return nil }
        keep { ($0.installing, $0.restarts) = (release.version, restarts) }
        return { [target, install, restarts] in UpdateFiles.replace(target, with: staged, install: install, opens: restarts) }
    }
}

/// The files of an update, away from the main thread.
enum UpdateFiles {
    struct Problem: Error { var text: String }

    static func verify(_ signature: Data, _ message: Data, _ key: Data) -> Bool {
        guard signature.count == 64, key.count == 32 else { return false }
        let signature = [UInt8](signature), message = [UInt8](message), key = [UInt8](key)
        return cra_signature_verify(signature, message, message.count, key) == 1
    }

    static func sha256(_ path: String) -> String? {
        guard let file = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? file.close() }
        var hash = cra_sha256(), digest = [UInt8](repeating: 0, count: 32)
        cra_sha256_start(&hash)
        do {
            while let some = try file.read(upToCount: 1 << 20), !some.isEmpty { some.withUnsafeBytes { cra_sha256_add(&hash, $0.bindMemory(to: UInt8.self).baseAddress, $0.count) } }
        } catch { return nil }
        cra_sha256_end(&hash, &digest)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// The download checked, and made what replaces Cra: its path.
    static func prepare(_ path: String, expected: String, version: DesktopVersion, install: DesktopUpdate.Install, in folder: String) throws -> String {
        guard sha256(path) == expected else {
            try? FileManager.default.removeItem(atPath: path)
            throw DesktopUpdate.Refusal.damaged
        }
        switch install {
        case .setup, .package: return path
        case .appImage:
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
            return path
        case .folder:
            let tar = Process()
            tar.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            tar.arguments = ["tar", "--zstd", "-xf", path, "-C", folder]
            (tar.standardOutput, tar.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice)
            try tar.run()
            tar.waitUntilExit()
            guard tar.terminationStatus == 0 else { throw Problem(text: "The update couldn’t be unpacked. It needs the programs tar and zstd, and room on the disk.") }
            try? FileManager.default.removeItem(atPath: path)
            let new = "\(folder)/cra", read = (try? String(contentsOfFile: "\(new)/cra/version", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard read == version.description, FileManager.default.isExecutableFile(atPath: "\(new)/cra-browser") else { throw DesktopUpdate.Refusal.damaged }
            return new
        }
    }

    /// Starts what waits for this process to end, puts `new` in Cra's place, and opens it when asked.
    static func replace(_ target: String, with new: String, install: DesktopUpdate.Install, opens: Bool) {
        #if os(Windows)
        guard install == .setup else { return }
        // /D= is the installer's last, with no quotes whatever is in it.
        let line = "\"\(new.replacingOccurrences(of: "/", with: "\\"))\" /S /WAIT=\(GetCurrentProcessId()) /OPEN=\(opens ? 1 : 0) /D=\(target.replacingOccurrences(of: "/", with: "\\"))"
        var units = Array(line.utf16) + [0], start = STARTUPINFOW(), made = PROCESS_INFORMATION()
        start.cb = DWORD(MemoryLayout<STARTUPINFOW>.size)
        guard CreateProcessW(nil, &units, nil, nil, false, DWORD(CREATE_NEW_PROCESS_GROUP), nil, nil, &start, &made) else { return }
        CloseHandle(made.hThread)
        CloseHandle(made.hProcess)
        #else
        guard install == .appImage || install == .folder, let script = Bundle.main.path(forResource: "update", ofType: "sh", inDirectory: "."),
              let text = try? String(contentsOfFile: script, encoding: .utf8) else { return }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        // By its text: the file is in what is replaced.
        shell.arguments = ["-c", text, "update.sh", String(ProcessInfo.processInfo.processIdentifier), new, target, opens ? "1" : "0"]
        shell.currentDirectoryURL = URL(fileURLWithPath: "/")
        shell.environment = ProcessInfo.processInfo.environment.filter { !["APPIMAGE", "APPDIR", "ARGV0", "OWD"].contains($0.key) }
        (shell.standardInput, shell.standardOutput, shell.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice, FileHandle.nullDevice)
        try? shell.run()
        #endif
    }
}

/// GitHub's answers: no cookies and nothing kept, https alone. One download, into a file.
final class UpdateTransfer: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    /// For the lists.
    static let small = URLSession(configuration: configuration, delegate: UpdateTransfer(to: "") { _, _ in }, delegateQueue: nil)
    private static var configuration: URLSessionConfiguration {
        let c = URLSessionConfiguration.ephemeral
        (c.httpCookieStorage, c.httpShouldSetCookies, c.urlCache, c.timeoutIntervalForRequest) = (nil, false, nil, 60)
        return c
    }
    static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        request.setValue(DesktopUpdate.agent, forHTTPHeaderField: "User-Agent")
        return request
    }

    private let path: String
    private let progress: @Sendable (Int64, Int64) -> Void
    private let lock = NSLock()
    private var session: URLSession?
    private var done: CheckedContinuation<Bool, Never>?
    private var moved = false, told = 0.0

    init(to path: String, progress: @escaping @Sendable (Int64, Int64) -> Void) { (self.path, self.progress) = (path, progress) }

    func run(_ url: URL) async -> Bool {
        await withCheckedContinuation { done in
            let session = URLSession(configuration: Self.configuration, delegate: self, delegateQueue: nil)
            lock.withLock { (self.done, self.session) = (done, session) }
            session.downloadTask(with: Self.request(url)).resume()
        }
    }
    func cancel() { lock.withLock { session }?.invalidateAndCancel() }

    func urlSession(_: URLSession, downloadTask task: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard (task.response as? HTTPURLResponse)?.statusCode == 200 else { return }
        moved = (try? FileManager.default.moveItem(atPath: location.path, toPath: path)) != nil
    }
    func urlSession(_: URLSession, downloadTask _: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten received: Int64, totalBytesExpectedToWrite expected: Int64) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - told >= 0.1 || received == expected else { return }
        told = now
        progress(received, expected)
    }
    func urlSession(_ session: URLSession, task _: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let done = lock.withLock { () -> CheckedContinuation<Bool, Never>? in
            defer { self.done = nil }
            return self.done
        }
        guard let done else { return }
        session.finishTasksAndInvalidate()
        done.resume(returning: error == nil && moved)
    }
    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(request.url?.scheme == "https" ? request : nil)
    }
}

extension Shell {
    var updateWindow: DesktopUpdate.Window? { shared.updates.window(in: window) }

    func run(update command: ShellCommand) -> Bool {
        guard let action = command.title.flatMap(DesktopUpdate.Action.init) else { return false }
        return shared.updates.run(action, in: self)
    }

    /// The card is in the sidebar; hidden, a toast says it (UpdateNotice.toast).
    func settleUpdate(active: Bool) {
        guard active, !incognito, let notice = UpdateNotice.toast(shared.updates.notice, told: shared.updates.told, sidebarVisible: sidebarVisible) else { return }
        shared.updates.told = notice
        toast("\(notice.title) \(notice.button)", updates: true)
    }
}
#endif
