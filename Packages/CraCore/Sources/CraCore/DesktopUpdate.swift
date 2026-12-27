import Foundation

/// A desktop release's version, as its tag has it after `desktop-v`: 0.1.0, or 0.1.0-alpha.2 before that.
public struct DesktopVersion: Comparable, Hashable, Codable, Sendable, CustomStringConvertible {
    public let numbers: [Int]
    /// "alpha" and 2.
    public let stage: String?
    public let step: Int

    public init?(_ text: String) {
        guard text.count <= 40, text.range(of: #"^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}(-[a-z]{1,12}\.[0-9]{1,6})?$"#, options: .regularExpression) != nil else { return nil }
        let halves = text.split(separator: "-"), numbers = halves[0].split(separator: ".").compactMap { Int($0) }
        let last = halves.count > 1 ? halves[1].split(separator: ".") : []
        (self.numbers, stage, step) = (numbers, last.first.map(String.init), last.count > 1 ? Int(last[1]) ?? 0 : 0)
        // One way to write each.
        guard description == text else { return nil }
    }

    public var isPrerelease: Bool { stage != nil }
    public var description: String { numbers.map(String.init).joined(separator: ".") + (stage.map { "-\($0).\(step)" } ?? "") }

    public static func < (a: Self, b: Self) -> Bool {
        if a.numbers != b.numbers { return a.numbers.lexicographicallyPrecedes(b.numbers) }
        // alpha, beta, rc, then the release itself.
        switch (a.stage, b.stage) {
        case (nil, _): return false
        case (_, nil): return true
        case let (x?, y?): return x == y ? a.step < b.step : x < y
        }
    }

    public init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let made = Self(text) else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a version: \(text)")) }
        self = made
    }
    public func encode(to encoder: Encoder) throws {
        var one = encoder.singleValueContainer()
        try one.encode(description)
    }
}

/// Updates on Windows and Linux (docs/desktop-updates.md): what is decided without the network, the disk or a window.
public enum DesktopUpdate {
    public static let repository = "JTCHE/yor"
    public static let checkInterval: TimeInterval = 8 * 60 * 60
    /// After a check nothing answered.
    public static let retryInterval: TimeInterval = 30 * 60
    public static let agent = "Yor"

    /// Settings ▸ System ▸ About ▸ Updates.
    public enum Mode: String, Codable, CaseIterable, Sendable {
        case automatic, tell, off
        public var title: String {
            switch self {
            case .automatic: L10n.tr("Automatic")
            case .tell: L10n.tr("Only tell me")
            case .off: L10n.tr("Off")
            }
        }
        public var detail: String {
            switch self {
            case .automatic: L10n.tr("Download updates in the background and install them on restart.")
            case .tell: L10n.tr("Cra says when a version is out, and downloads it when you ask.")
            case .off: L10n.tr("Cra looks for a version only when you press Check for Updates…")
            }
        }
    }

    // MARK: How this Cra was installed

    public enum Install: String, Codable, Sendable {
        /// Windows' installer; an AppImage; a folder of the person's own.
        case setup, appImage, folder
        /// Our .deb, .rpm and Arch packages: the package manager puts the new one in, once the person has given their password.
        case deb, rpm, arch
        /// Another package manager's, or a folder Cra can't write in: it is only told.
        case package

        public func file(_ version: DesktopVersion) -> String? {
            switch self {
            case .setup: "Yor-Setup-\(version).exe"
            case .appImage: "Yor-\(version)-x86_64.AppImage"
            case .folder: "yor-linux-x64.tar.zst"
            case .deb: "yor-browser_\(version)_amd64.deb"
            case .rpm: "yor-browser-\(version)-1.x86_64.rpm"
            // Arch has no - in a version.
            case .arch: "yor-browser-\(version.description.replacingOccurrences(of: "-", with: ""))-1-x86_64.pkg.tar.zst"
            case .package: nil
            }
        }

        public var isPackage: Bool {
            switch self {
            case .deb, .rpm, .arch: true
            case .setup, .appImage, .folder, .package: false
            }
        }

        /// `appImage`: the file it runs from. `marked`: a package of ours (.cra-package); `uninstaller`, `script`: with the
        /// installer's uninstall.exe, with install.sh, which a distribution's package leaves out. `writable`: the folder
        /// that holds what would be replaced takes new files. `keyed`: the build has a public key to check with.
        /// `manager`: the package manager that has it, and whose own program there is to ask for the password.
        public static func found(windows: Bool, appImage: Bool, marked: Bool, uninstaller: Bool, script: Bool, writable: Bool, keyed: Bool, manager: Install? = nil) -> Install {
            if keyed, !windows, !appImage, marked, !script, let manager, manager.isPackage { return manager }
            guard writable, keyed else { return .package }
            if windows { return marked && uninstaller ? .setup : .package }
            if appImage { return .appImage }
            return marked && script ? .folder : .package
        }
    }

    /// Where apt and dnf find Yor (docs/package-repositories.md).
    public static let packages = "packages.yorbrowser.com"

    /// Which of our packages Yor updates itself, with the person's password: `dpkg`, dpkg has one; `pacman`, the names of its local
    /// database; `rpm`, there is a program for them. nil when none has it, or when a repository brings the next one: the AUR's
    /// package has another name, and apt's and dnf's settings, the text of `repositories`, have ours.
    public static func manager(dpkg: Bool, pacman: [String], rpm: Bool, repositories: [String]) -> Install? {
        if pacman.contains(where: { $0.range(of: "^yor-browser-[0-9]", options: .regularExpression) != nil }) { return .arch }
        guard dpkg || rpm, !knowsRepository(repositories) else { return nil }
        return dpkg ? .deb : .rpm
    }

    /// Whether one of these files has our repository, switched on: apt's .list and .sources, dnf's and zypper's .repo. A later file
    /// changes the .repo sections of an earlier one, as dnf's own changes do.
    private static func knowsRepository(_ files: [String]) -> Bool {
        var sections: [String: (ours: Bool, on: Bool)] = [:]
        for text in files {
            var section: String?, stanza = (ours: false, on: true)
            for line in text.split(separator: "\n", omittingEmptySubsequences: false).map({ $0.trimmingCharacters(in: .whitespaces) }) + [""] {
                if line.hasPrefix("#") { continue }
                if line.hasPrefix("["), line.hasSuffix("]") { section = String(line.dropFirst().dropLast()) }
                let ours = line.contains("https://\(packages)/")
                if line.hasPrefix("deb "), ours { return true }
                if line.isEmpty {
                    if section == nil, stanza.ours, stanza.on { return true }
                    stanza = (false, true)
                }
                guard let mark = line.firstIndex(where: { $0 == ":" || $0 == "=" }) else { continue }
                let name = line[..<mark].trimmingCharacters(in: .whitespaces).lowercased(), value = line[line.index(after: mark)...].trimmingCharacters(in: .whitespaces).lowercased()
                let off = ["0", "no", "false", "off"].contains(value)
                if let section {
                    var kept = sections[section] ?? (false, true)
                    if name == "baseurl" { kept.ours = ours }
                    if name == "enabled" { kept.on = !off }
                    sections[section] = kept
                } else {
                    if name == "uris", ours { stanza.ours = true }
                    if name == "enabled" { stanza.on = !off }
                }
            }
        }
        return sections.values.contains { $0.ours && $0.on }
    }

    // MARK: What GitHub has

    public struct Release: Equatable, Sendable {
        public var version: DesktopVersion
        public var notes: [String]
        public init(version: DesktopVersion, notes: [String]) { (self.version, self.notes) = (version, notes) }
    }

    /// Where the releases are. The addresses are made here: none is taken from the answer.
    public struct Source: Equatable, Sendable {
        public var list: String
        var files: String
        var pages: String
        public static let gitHub = Source(list: "https://api.github.com/repos/\(repository)/releases?per_page=30",
                                          files: "https://github.com/\(repository)/releases/download/", pages: "https://github.com/\(repository)/releases/tag/")
        /// A test's, on this computer only.
        public init?(test base: String) {
            guard let url = URL(string: base), url.scheme == "https", url.host == "localhost", url.user == nil else { return nil }
            (list, files, pages) = ("\(base)/releases", "\(base)/download/", "\(base)/tag/")
        }
        private init(list: String, files: String, pages: String) { (self.list, self.files, self.pages) = (list, files, pages) }

        public func file(_ name: String, of version: DesktopVersion) -> URL? { URL(string: "\(files)desktop-v\(version)/\(name)") }
        public func page(_ version: DesktopVersion) -> String { "\(pages)desktop-v\(version)" }
    }

    private struct Listed: Decodable { var tag_name: String; var draft: Bool?; var prerelease: Bool?; var body: String? }

    /// The newest release above `current`, nil when there is none; throws when the answer isn't a list of releases.
    public static func newest(in data: Data, above current: DesktopVersion) throws -> Release? {
        try JSONDecoder().decode([Listed].self, from: data).compactMap { each -> Release? in
            guard each.draft != true, each.tag_name.hasPrefix("desktop-v"), let version = DesktopVersion(String(each.tag_name.dropFirst(9))), version > current,
                  current.isPrerelease || !(version.isPrerelease || each.prerelease == true) else { return nil }
            return Release(version: version, notes: UpdateChangelog.changes(in: each.body ?? "").map(plain))
        }.max { $0.version < $1.version }
    }

    /// A note without Markdown's marks.
    private static func plain(_ note: String) -> String { note.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "") }

    // MARK: What may be installed

    public enum Refusal: Error, Equatable, Sendable {
        case unsigned, badSignature, otherVersion, noFile, damaged

        public var text: String {
            switch self {
            case .unsigned: L10n.tr("This update isn’t signed, so Cra won’t install it.")
            case .badSignature: L10n.tr("This update’s signature isn’t Cra’s, so Cra won’t install it.")
            case .otherVersion: L10n.tr("This update’s signature is another version’s, so Cra won’t install it.")
            case .noFile: L10n.tr("This update has no file for this computer.")
            case .damaged: L10n.tr("The download isn’t the file that was signed, so Cra won’t install it.")
            }
        }
    }

    public static let sums = "SHA256SUMS", signature = "SHA256SUMS.sig"

    /// The public key, 32 bytes, from base64; nil for anything else, the empty one of a build without it included.
    public static func key(_ text: String) -> Data? { Data(base64Encoded: text).flatMap { $0.count == 32 && $0.contains { $0 != 0 } ? $0 : nil } }

    /// The SHA-256 the signed list gives for this computer's file. `verify`: Ed25519, of a signature, a message and a key.
    public static func expected(sums: Data, signature: Data?, key: Data, version: DesktopVersion, install: Install,
                                verify: (_ signature: Data, _ message: Data, _ key: Data) -> Bool) -> Result<String, Refusal> {
        guard let signature, !signature.isEmpty else { return .failure(.unsigned) }
        guard signature.count == 64, key.count == 32, verify(signature, sums, key) else { return .failure(.badSignature) }
        // Nothing of the list is read before that.
        var files: [String: String] = [:]
        for line in String(decoding: sums, as: UTF8.self).split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2, parts[0].range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil else { continue }
            // sha256sum's mark: a space, or a star for a binary file.
            let name = parts[1].first == " " || parts[1].first == "*" ? String(parts[1].dropFirst()) : parts[1]
            guard files.updateValue(parts[0], forKey: name) == nil else { return .failure(.damaged) }
        }
        guard [Install.setup, .appImage].contains(where: { files[$0.file(version)!] != nil }) else { return .failure(.otherVersion) }
        guard let name = install.file(version), let sum = files[name] else { return .failure(.noFile) }
        return .success(sum)
    }

    // MARK: What is kept between runs

    /// update.json.
    public struct Record: Codable, Equatable, Sendable {
        public var mode: Mode
        public var checked: Date?
        /// The version that ran last, and the one being installed as it ended.
        public var ran: DesktopVersion?
        public var installing: DesktopVersion?
        /// It restarts by itself after that.
        public var restarts: Bool
        /// By itself, with nobody there.
        public var away: Bool
        /// Its installation didn't work: not downloaded again by itself.
        public var failed: DesktopVersion?

        public init(mode: Mode = .automatic) { (self.mode, restarts, away) = (mode, false, false) }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            mode = (try? c.decodeIfPresent(Mode.self, forKey: .mode)) ?? .automatic
            checked = try? c.decodeIfPresent(Date.self, forKey: .checked)
            ran = try? c.decodeIfPresent(DesktopVersion.self, forKey: .ran)
            installing = try? c.decodeIfPresent(DesktopVersion.self, forKey: .installing)
            restarts = (try? c.decodeIfPresent(Bool.self, forKey: .restarts)) ?? false
            away = (try? c.decodeIfPresent(Bool.self, forKey: .away)) ?? false
            failed = try? c.decodeIfPresent(DesktopVersion.self, forKey: .failed)
        }

        public struct Start: Equatable, Sendable {
            /// Now runs for the first time over an older one; this one could not be installed; Cra restarted for it.
            public var updatedTo: DesktopVersion?
            public var failed: DesktopVersion?
            public var restarted: Bool
            public var away = false
        }
        /// Cra `version` starts.
        public mutating func starts(_ version: DesktopVersion) -> Start {
            let start = Start(updatedTo: ran.flatMap { $0 < version ? version : nil }, failed: installing.flatMap { $0 > version ? $0 : nil }, restarted: installing != nil && restarts, away: installing != nil && restarts && away)
            failed = start.failed ?? failed.flatMap { $0 > version ? $0 : nil }
            (ran, installing, restarts, away) = (version, nil, false, false)
            return start
        }

        /// Whether to look now, by itself. A clock set back doesn't stop it.
        public func isDue(now: Date) -> Bool {
            guard mode != .off else { return false }
            guard let checked else { return true }
            return now.timeIntervalSince(checked) >= DesktopUpdate.checkInterval || checked > now
        }

        /// Whether it is downloaded without a click.
        public func downloads(_ version: DesktopVersion, install: Install) -> Bool { mode == .automatic && install != .package && !install.isPackage && version != failed }
    }

    // MARK: Restarting by itself

    /// SoftwareUpdater.considerAutoRestart: the person is away, with Cra behind the others for ten minutes and nothing touched for
    /// two, or nothing touched for thirty. `quick`: a test's seconds, in place of them all.
    public static func isAway(background: TimeInterval, idle: TimeInterval, quick: TimeInterval? = nil) -> Bool {
        (background >= quick ?? 600 && idle >= quick ?? 120) || idle >= quick ?? 1800
    }

    // MARK: A download the network ended

    /// Waited before each try after the first; what has come is kept, and asked for from there.
    public static let resumes: [TimeInterval] = [2, 10, 60]

    /// What the server's answer to "from `had` bytes on" does to them.
    public enum Resume: Equatable, Sendable { case append(total: Int64), restart, fail }
    public static func resume(status: Int, contentRange: String?, had: Int64) -> Resume {
        switch status {
        // "bytes 100-199/200"
        case 206:
            guard let range = contentRange?.split(separator: " ").last, let from = range.split(separator: "-").first.flatMap({ Int64($0) }), from == had,
                  let total = range.split(separator: "/").last.flatMap({ Int64($0) }), total > had else { return .fail }
            return .append(total: total)
        case 200: return .restart
        default: return .fail
        }
    }

    /// SoftwareUpdater.lastCheckSummary.
    public static func lastCheck(_ checked: Date?, updates: Bool, now: Date, timeZone: TimeZone = .current) -> String {
        guard updates else { return L10n.tr("Development builds don’t update.") }
        guard let checked else { return L10n.tr("Not checked yet.") }
        let format = DateFormatter()
        (format.locale, format.timeZone) = (Locale(identifier: L10n.language == "en" ? "en_US_POSIX" : L10n.language), timeZone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        format.dateFormat = calendar.isDate(checked, inSameDayAs: now) ? L10n.tr("'today at' HH:mm") : L10n.tr("d MMMM 'at' HH:mm")
        return L10n.tr("Last checked \(format.string(from: checked)).")
    }

    // MARK: Where it is, and its window

    public enum Phase: Equatable, Sendable {
        case idle, checking, upToDate
        case found(Release)
        case downloading(Release, received: Int64, expected: Int64)
        case preparing(Release)
        case ready(Release)
        case installing(Release)
        case failed(String, Release?)

        public var release: Release? {
            switch self {
            case .idle, .checking, .upToDate: nil
            case .found(let r), .downloading(let r, _, _), .preparing(let r), .ready(let r), .installing(let r): r
            case .failed(_, let r): r
            }
        }
        /// Something is under way: a check waits.
        public var isBusy: Bool {
            switch self {
            case .checking, .downloading, .preparing, .installing: true
            default: false
            }
        }
        /// What the banner tells (UpdateNotice.current's arguments).
        public var readyVersion: String? { if case .ready(let r) = self { r.version.description } else { nil } }
        public var foundVersion: String? { if case .found(let r) = self { r.version.description } else { nil } }
    }

    public enum Action: String, Codable, Sendable { case check, download, restart, page, later, banner, dismiss }

    /// The updater's window (UpdaterWindow.swift).
    public struct Window: Encodable, Equatable, Sendable {
        public struct Button: Encodable, Equatable, Sendable { public var title: String; public var action: Action }
        /// "0.1.0-alpha.2", under the name.
        public var version: String
        public var status: String
        public var button: Button?
        /// Under it, as plain text.
        public var plain: Button?
        /// 0 to 1; -1 while how much there is isn't known.
        public var progress: Double?
        public var label: String?
        /// Its changes, in a column of their own; empty: "Release notes are unavailable."
        public var notes: [String]?
    }

    public static func window(_ phase: Phase, version: DesktopVersion, install: Install) -> Window {
        var w = Window(version: version.description, status: "")
        let cancel = Window.Button(title: L10n.tr("Cancel"), action: .later), close = Window.Button(title: L10n.tr("Close"), action: .later)
        switch phase {
        case .idle, .upToDate: (w.status, w.plain) = (L10n.tr("Your browser is up to date"), close)
        case .checking: (w.status, w.plain, w.progress) = (L10n.tr("Checking for updates…"), cancel, -1)
        case .found(let r):
            w.notes = r.notes
            w.plain = .init(title: L10n.tr("Remind me Later"), action: .later)
            if install == .package {
                w.status = L10n.tr("You have v\(version). v\(r.version) is out: update Cra the way you installed it.")
                w.button = .init(title: L10n.tr("Open its Page"), action: .page)
            } else {
                w.status = L10n.tr("You have v\(version). Would you like to download v\(r.version) now?")
                w.button = .init(title: L10n.lookup(L10n.key("Download action"), english: "Download"), action: .download)
            }
        case .downloading(_, let received, let expected):
            w.status = L10n.tr("Downloading…")
            w.progress = expected > 0 ? min(1, max(0, Double(received) / Double(expected))) : -1
            w.label = expected > 0 ? L10n.tr("\(size(received)) of \(size(expected))") : nil
            w.plain = cancel
        case .preparing: (w.status, w.progress) = (L10n.tr("Preparing update…"), -1)
        case .ready(let r):
            w.notes = r.notes
            w.status = install.isPackage ? L10n.tr("v\(r.version) is ready. Your computer asks for your password to install it.") : L10n.tr("You have v\(version). Would you like to install v\(r.version) now?")
            (w.button, w.plain) = (.init(title: L10n.tr("Install and Relaunch"), action: .restart), .init(title: L10n.tr("Remind me Later"), action: .later))
        case .installing: (w.status, w.progress) = (L10n.tr("Installing update…"), -1)
        case .failed(let why, let release):
            (w.status, w.plain) = (why, close)
            if release != nil { w.button = .init(title: L10n.tr("Download Manually"), action: .page) }
        }
        return w
    }

    static func size(_ bytes: Int64) -> String { String(format: "%.1f ", locale: Locale(identifier: "en_US_POSIX"), Double(bytes) / 1_000_000) + L10n.tr("MB") }

    /// The sidebar's card (UpdateBanner.swift).
    public struct Banner: Encodable, Equatable, Sendable {
        public struct Row: Encodable, Equatable, Sendable { public var id: UpdatedCardRow; public var title: String }
        public var title: String
        public var subtitle: String
        /// "Yor updated!" has rows in the place of a subtitle (UpdatedCard).
        public var rows: [Row]?
        public init(title: String, subtitle: String, rows: [Row]? = nil) { (self.title, self.subtitle, self.rows) = (title, subtitle, rows) }
    }
    /// `updatedTo`: the first run of a version, until the card is closed or something newer is told.
    public static func banner(_ phase: Phase, dismissed: Bool, updatedTo: DesktopVersion?, rows: [UpdatedCardRow] = UpdatedCardRow.allCases) -> Banner? {
        if let notice = UpdateNotice.current(ready: phase.readyVersion, found: phase.foundVersion, dismissed: dismissed) { return .init(title: notice.title, subtitle: notice.subtitle) }
        // Refused, or not installed: never passed over in silence.
        if case .failed(_, _?) = phase { return .init(title: L10n.tr("The update wasn’t installed"), subtitle: L10n.tr("Click to see why")) }
        return updatedTo.map { _ in .init(title: L10n.tr("Cra updated!"), subtitle: "", rows: rows.map { .init(id: $0, title: $0.title) }) }
    }
}
