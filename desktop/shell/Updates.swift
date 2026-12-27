#if !canImport(Darwin)
import CraCore
import Foundation
import Observation
import Signature
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Updates from GitHub's releases (docs/desktop-updates.md), one for every window: what SoftwareUpdater is on the Mac. What is
/// decided is DesktopUpdate's.
@MainActor
@Observable
final class Updates {
    /// A test's releases, on this computer only, and what it says this Cra is (CRA_UPDATE_TEST).
    private struct Test: Decodable { var feed: String; var key: String; var version: DesktopVersion; var install: DesktopUpdate.Install; var target: String; var asks: String?; var root: String? }
    private struct Unreachable: Error {}

    /// nil: a build with no version, which never updates.
    let version: DesktopVersion?
    let install: DesktopUpdate.Install
    @ObservationIgnored let source: DesktopUpdate.Source
    @ObservationIgnored private let key: Data?
    /// What is replaced: Cra's folder, or its AppImage.
    @ObservationIgnored private let target: String
    /// pkexec, which asks for the password.
    @ObservationIgnored private let asks: String
    @ObservationIgnored private let file = JSONStore<DesktopUpdate.Record>("update.json")
    /// Cra restarted for an update: every window comes back.
    let restarted: Bool
    /// By itself, while the person was away.
    let restartedAway: Bool

    private(set) var phase = DesktopUpdate.Phase.idle
    private(set) var record: DesktopUpdate.Record
    /// The window that shows the updater's.
    private(set) var shownIn: UUID?
    private(set) var dismissed = false
    private(set) var updatedTo: DesktopVersion?
    /// Its card's rows, as when it came: one that was clicked stays until it closes.
    @ObservationIgnored var updatedRows = UpdatedCardRow.allCases
    @ObservationIgnored var told: UpdateNotice?
    /// The file that is ready, or the folder.
    @ObservationIgnored private var staged: String?
    @ObservationIgnored private var stagedSum: String?
    @ObservationIgnored private var restarts = false
    @ObservationIgnored private var away = false
    /// Cra went behind the other applications.
    @ObservationIgnored var behindSince: Date?
    /// The package manager has put the new one in: only a restart is left.
    @ObservationIgnored private var isIn = false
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
            asks = test.asks ?? "/usr/bin/pkexec"
            // `root`: a made-up computer, where who has the package is found.
            let install = test.root.map { [asks] in UpdatePackages.manager(of: test.target, asks: asks, root: $0) ?? .package } ?? test.install
            (self.source, key, version, self.install, target) = (source, DesktopUpdate.key(test.key), test.version, install, test.target)
        } else {
            source = .gitHub
            asks = "/usr/bin/pkexec"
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
            install = .found(windows: windows, appImage: image != nil, marked: files.fileExists(atPath: "\(folder)/.yor-package"), uninstaller: files.fileExists(atPath: "\(folder)/uninstall.exe"),
                             script: files.fileExists(atPath: "\(folder)/install.sh"), writable: writable, keyed: key != nil, manager: UpdatePackages.manager(of: folder, asks: asks))
        }
        guard let version else {
            (self.record, restarted, restartedAway) = (record, false, false)
            return
        }
        let start = record.starts(version)
        (self.record, restarted, restartedAway, updatedTo) = (record, start.restarted, start.away, start.updatedTo)
        file.save(record)
        Self.sweep(keeping: nil)
        if let failed = start.failed {
            phase = .failed(L10n.tr("Cra \(failed) couldn’t be installed. Quit Cra and try again, or install it yourself."), .init(version: failed, notes: []))
        }
        watchAway()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(test == nil ? 10 : 0))
            while let self {
                if self.phase.readyVersion == nil, !self.phase.isBusy, self.again && self.record.mode != .off || self.record.isDue(now: Date()), Date() >= self.retryAt { await self.look(byHand: false) }
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    /// All but what has come of a file: the next download goes on from there. `keeping`: that one alone.
    private static func sweep(keeping name: String?) {
        for each in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where !each.hasSuffix(".part") || name != nil && each != name {
            try? FileManager.default.removeItem(atPath: "\(folder)/\(each)")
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
    var banner: DesktopUpdate.Banner? { DesktopUpdate.banner(phase, dismissed: dismissed, updatedTo: updatedTo, rows: updatedRows) }
    var notice: UpdateNotice? { .current(ready: phase.readyVersion, found: phase.foundVersion, dismissed: dismissed) }
    /// This version's own page.
    var notes: String { version.map(source.page) ?? "https://github.com/\(DesktopUpdate.repository)/releases" }
    var settings: DesktopSettings.Updates {
        .init(version: version, mode: record.mode, install: install, checked: DesktopUpdate.lastCheck(record.checked, updates: version != nil, now: Date()))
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
            if byHand { phase = .failed(L10n.tr("Cra couldn’t reach GitHub to look for updates. Try again later."), nil) }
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
            // The version is in the part's name, for the folder's own file has none.
            let folder = Self.folder, path = "\(folder)/\(name)", part = "\(release.version)-\(name).part"
            Self.sweep(keeping: part)
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            guard let url = source.file(name, of: release.version) else { throw Unreachable() }
            for wait in DesktopUpdate.resumes + [nil] {
                let transfer = UpdateTransfer(to: "\(folder)/\(part)") { [weak self] received, expected in
                    Task { @MainActor in
                        guard let self, mine == self.turn, case .downloading = self.phase else { return }
                        self.phase = .downloading(release, received: received, expected: expected)
                    }
                }
                self.transfer = transfer
                if await transfer.run(url) { break }
                guard mine == turn else { return }
                guard let wait else { throw Unreachable() }
                try await Task.sleep(for: .seconds(wait))
                guard mine == turn else { return }
            }
            guard mine == turn else { return }
            try FileManager.default.moveItem(atPath: "\(folder)/\(part)", toPath: path)
            phase = .preparing(release)
            let install = install, version = release.version
            let ready = try await Task.detached { try UpdateFiles.prepare(path, expected: expected, version: version, install: install, in: folder) }.value
            guard mine == turn else { return }
            (self.transfer, staged, stagedSum, isIn) = (nil, ready, expected, false)
            phase = .ready(release)
        } catch let refusal as DesktopUpdate.Refusal {
            fails(refusal.text)
        } catch let problem as UpdateFiles.Problem {
            fails(problem.text)
        } catch {
            guard mine == turn else { return }
            retryAt = Date().addingTimeInterval(DesktopUpdate.retryInterval)
            if byHand { return fails(L10n.tr("The download didn’t finish. Try again later.")) }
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
        guard case .ready = phase, staged != nil else { return false }
        let shared = shell.shared
        let go = { [weak self] in
            guard let self, case .ready = self.phase else { return }
            if self.install.isPackage, !self.isIn { self.installPackage(shared) } else { self.leave(shared, away: false) }
        }
        let running = (shared.downloads.live + shared.incognitoDownloads.live).contains { $0.running }
        guard let dialog = DesktopDialog.quit(QuitPrompt.on(source: .appMenu, downloadsRunning: running, warnBeforeQuitting: false)) else {
            go()
            return true
        }
        shownIn = nil
        return shell.ask(dialog) { n, _ in if n == 0 { go() } }
    }

    /// Quits and opens again, for a setting Cra reads as it starts. An update that is ready goes in on the way.
    func reopen(_ shared: Shared) {
        restarts = true
        #if os(Windows)
        // Chrome's own way; the installer opens Cra itself.
        shared.tellEngine(staged == nil ? "restart" : "quit")
        #else
        shared.tellEngine("quit")
        #endif
        Task { [weak self] in
            // A page kept Cra open.
            try? await Task.sleep(for: .seconds(30))
            if let self, case .installing = self.phase {} else { self?.restarts = false }
        }
    }

    private func leave(_ shared: Shared, away: Bool) {
        guard let release = phase.release else { return }
        (restarts, self.away, phase) = (true, away, .installing(release))
        shared.tellEngine("quit")
        Task { [weak self] in
            // A page kept Cra open.
            try? await Task.sleep(for: .seconds(30))
            guard let self, case .installing = self.phase else { return }
            (self.restarts, self.away, self.phase, self.shownIn) = (false, false, .ready(release), nil)
        }
    }

    /// The package manager takes the package, once the system has asked for the password: Cra never sees it.
    private func installPackage(_ shared: Shared) {
        guard case .ready(let release) = phase, let staged, let sum = stagedSum else { return }
        phase = .installing(release)
        let asks = asks, kind = install, helper = Bundle.main.path(forResource: "install-package", ofType: "sh", inDirectory: ".")
        Task { [weak self] in
            let ended = await Task.detached { UpdatePackages.install(staged, sum: sum, kind: kind, helper: helper, asks: asks) }.value
            guard let self, case .installing = self.phase else { return }
            switch ended {
            case .done:
                self.isIn = true
                self.leave(shared, away: false)
            // They closed the question.
            case .refused: self.phase = .ready(release)
            case .failed: self.phase = .failed(L10n.tr("Your package manager couldn’t install the update."), release)
            }
        }
    }

    // MARK: Away

    /// CRA_UPDATE_IDLE_SECONDS, a test's.
    @ObservationIgnored private let quick = ProcessInfo.processInfo.environment["CRA_UPDATE_IDLE_SECONDS"].flatMap(TimeInterval.init)

    /// SoftwareUpdater.scheduleAutoRestart: each minute an update waits, the engine is asked how long nothing was touched.
    private func watchAway() {
        Task { [weak self, quick] in
            while self != nil {
                try? await Task.sleep(for: .seconds(max(1, min(60, quick ?? 60))))
                guard let self else { return }
                if case .ready = self.phase, self.record.mode == .automatic, !self.install.isPackage { Shared.running?.tellEngine("idle") }
            }
        }
    }

    /// The engine's answer (Shell+System.swift).
    func idle(_ seconds: Int, apps: Bool, _ shared: Shared) {
        guard case .ready = phase, record.mode == .automatic, !install.isPackage, staged != nil,
              DesktopUpdate.isAway(background: behindSince.map { Date().timeIntervalSince($0) } ?? 0, idle: TimeInterval(seconds), quick: quick) else { return }
        if let why = apps ? "an installed site's app is open" : shared.staysOpen { return CraLog.note("automatic update waits: \(why)") }
        CraLog.note("restarting to install the downloaded update")
        leave(shared, away: true)
    }

    /// Cra ends, everything saved but this. What is ready goes in once the process has: a program of its own waits for it.
    func leaves() -> (() -> Void)? {
        defer { file.flush() }
        guard let staged, let release = phase.release, !install.isPackage || isIn else {
            #if os(Windows)
            return nil
            #else
            // Nothing new to put in its place: it only opens again.
            return restarts ? { [target] in UpdateFiles.replace(target, with: "", install: .folder, opens: true) } : nil
            #endif
        }
        keep { ($0.installing, $0.restarts, $0.away) = (release.version, restarts, away) }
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
        case .setup, .package, .deb, .rpm, .arch: return path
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
            guard tar.terminationStatus == 0 else { throw Problem(text: L10n.tr("The update couldn’t be unpacked. It needs the programs tar and zstd, and room on the disk.")) }
            try? FileManager.default.removeItem(atPath: path)
            let new = "\(folder)/yor", read = (try? String(contentsOfFile: "\(new)/yor/version", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard read == version.description, FileManager.default.isExecutableFile(atPath: "\(new)/yor-browser") else { throw DesktopUpdate.Refusal.damaged }
            return new
        }
    }

    /// Starts what waits for this process to end, puts `new` in Cra's place, and opens it when asked.
    static func replace(_ target: String, with new: String, install: DesktopUpdate.Install, opens: Bool) {
        #if os(Windows)
        guard install == .setup else { return }
        // /D= is the installer's last, with no quotes whatever is in it.
        startProgram("\"\(new.replacingOccurrences(of: "/", with: "\\"))\" /S /WAIT=\(ProcessInfo.processInfo.processIdentifier) /OPEN=\(opens ? 1 : 0) /D=\(target.replacingOccurrences(of: "/", with: "\\"))")
        #else
        // A package is in already: only what opens it again is left.
        guard install != .setup, install != .package, let script = Bundle.main.path(forResource: "update", ofType: "sh", inDirectory: "."),
              let text = try? String(contentsOfFile: script, encoding: .utf8) else { return }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        // By its text: the file is in what is replaced.
        shell.arguments = ["-c", text, "update.sh", String(ProcessInfo.processInfo.processIdentifier), install.isPackage ? "" : new, target, opens ? "1" : "0"]
        shell.currentDirectoryURL = URL(fileURLWithPath: "/")
        shell.environment = ProcessInfo.processInfo.environment.filter { !["APPIMAGE", "APPDIR", "ARGV0", "OWD"].contains($0.key) }
        (shell.standardInput, shell.standardOutput, shell.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice, FileHandle.nullDevice)
        try? shell.run()
        #endif
    }
}

/// Our packages, on Linux: which package manager has Cra, and its own program run as root through pkexec, whose window asks for the password.
enum UpdatePackages {
    enum End { case done, refused, failed }

    /// nil: none of the three has it, a repository brings its next version, or nothing can ask for the password.
    static func manager(of folder: String, asks: String, root: String = "") -> DesktopUpdate.Install? {
        #if os(Windows)
        return nil
        #else
        let files = FileManager.default
        // The AUR's package leaves that program out.
        guard files.isExecutableFile(atPath: asks), files.fileExists(atPath: "\(folder)/yor/install-package.sh") else { return nil }
        // The last ones are what `dnf config-manager setopt` writes, over the others.
        let folders = ["/etc/apt/sources.list.d", "/etc/yum.repos.d", "/etc/zypp/repos.d", "/etc/dnf/repos.override.d"]
        let repositories = ["/etc/apt/sources.list"] + folders.flatMap { folder in
            ((try? files.contentsOfDirectory(atPath: root + folder)) ?? []).filter { [".list", ".sources", ".repo"].contains(where: $0.hasSuffix) }.sorted().map { "\(folder)/\($0)" }
        }
        return DesktopUpdate.manager(dpkg: files.fileExists(atPath: "\(root)/var/lib/dpkg/info/yor-browser.list"), pacman: (try? files.contentsOfDirectory(atPath: "\(root)/var/lib/pacman/local")) ?? [],
                                     rpm: ["/usr/bin/dnf", "/usr/bin/zypper"].contains { files.isExecutableFile(atPath: root + $0) },
                                     repositories: repositories.compactMap { try? String(contentsOfFile: root + $0, encoding: .utf8) })
        #endif
    }

    static func install(_ package: String, sum: String, kind: DesktopUpdate.Install, helper: String?, asks: String) -> End {
        guard let helper else { return .failed }
        let run = Process()
        run.executableURL = URL(fileURLWithPath: asks)
        run.arguments = [helper, kind.rawValue, package, sum]
        run.currentDirectoryURL = URL(fileURLWithPath: "/")
        (run.standardInput, run.standardOutput, run.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice, FileHandle.nullDevice)
        guard (try? run.run()) != nil else { return .failed }
        run.waitUntilExit()
        // pkexec's: 126 for a window closed, 127 for no right to it.
        return run.terminationStatus == 0 ? .done : run.terminationStatus == 126 ? .refused : .failed
    }
}

/// GitHub's answers: no cookies and nothing kept, https alone. One download, into a file, which goes on where an earlier one ended.
final class UpdateTransfer: NSObject, URLSessionDataDelegate, @unchecked Sendable {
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
        #if os(Windows)
        // Under Wine, and maybe on Windows, Foundation waits for ever for a second answer on the same connection.
        request.setValue("close", forHTTPHeaderField: "Connection")
        #endif
        return request
    }

    private let path: String
    private let progress: @Sendable (Int64, Int64) -> Void
    private let lock = NSLock()
    private var session: URLSession?
    private var done: CheckedContinuation<Bool, Never>?
    private var file: FileHandle?
    private var had: Int64 = 0, received: Int64 = 0, expected: Int64 = 0, told = 0.0

    init(to path: String, progress: @escaping @Sendable (Int64, Int64) -> Void) { (self.path, self.progress) = (path, progress) }

    func run(_ url: URL) async -> Bool {
        await withCheckedContinuation { done in
            let session = URLSession(configuration: Self.configuration, delegate: self, delegateQueue: nil)
            lock.withLock { (self.done, self.session) = (done, session) }
            var request = Self.request(url)
            had = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.int64Value ?? 0
            if had > 0 { request.setValue("bytes=\(had)-", forHTTPHeaderField: "Range") }
            session.dataTask(with: request).resume()
        }
    }
    func cancel() { lock.withLock { session }?.invalidateAndCancel() }

    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard !path.isEmpty else { return completionHandler(.allow) }
        let http = response as? HTTPURLResponse
        switch DesktopUpdate.resume(status: http?.statusCode ?? 0, contentRange: http?.value(forHTTPHeaderField: "Content-Range"), had: had) {
        case .append(let total): (received, expected) = (had, total)
        case .restart:
            try? FileManager.default.removeItem(atPath: path)
            guard FileManager.default.createFile(atPath: path, contents: nil) else { return completionHandler(.cancel) }
            (received, expected) = (0, response.expectedContentLength)
        case .fail:
            // It doesn't go on from what there is: from nothing the next time.
            if had > 0 { try? FileManager.default.removeItem(atPath: path) }
            return completionHandler(.cancel)
        }
        file = FileHandle(forWritingAtPath: path)
        guard let file, (try? file.seekToEnd()) != nil else { return completionHandler(.cancel) }
        completionHandler(.allow)
    }
    func urlSession(_: URLSession, dataTask task: URLSessionDataTask, didReceive data: Data) {
        guard let file else { return }
        guard (try? file.write(contentsOf: data)) != nil else { return task.cancel() }
        received += Int64(data.count)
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
        let written = file != nil && (try? file?.close()) != nil
        done.resume(returning: error == nil && written && (expected <= 0 || received == expected))
    }
    func urlSession(_: URLSession, task: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        var request = request
        if let range = task.originalRequest?.value(forHTTPHeaderField: "Range") { request.setValue(range, forHTTPHeaderField: "Range") }
        completionHandler(request.url?.scheme == "https" ? request : nil)
    }
}

extension Shell {
    var updateWindow: DesktopUpdate.Window? { shared.updates.window(in: window) }

    func run(update command: ShellCommand) -> Bool {
        // A row of "Yor updated!": the card stays, for the others.
        if command.title == "row" {
            guard let version = shared.updates.updatedTo, let row = command.url.flatMap(UpdatedCardRow.init) else { return false }
            if row == .star { store.settings.answerStarRow() }
            let url = row.desktopURL(version: shared.updates.source.page(version))
            // Where Air Traffic Control sends it, as an address typed in the bar (#1334).
            if let space = store.settings.space(forTypedURL: url), store.space(space) != nil, !store.isStandalone(space: space) { store.createTab(url: url, in: space, select: true) } else { open(page: url, inProfile: nil) }
            return true
        }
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
