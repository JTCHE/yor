import Foundation

/// Settings ▸ Extensions on Windows and Linux (ExtensionsPane): what each profile has, as the engine lists it, laid out as the
/// Mac's (ExtensionsLayout), and what sharing one asks and does (SharedExtensions). There are no copies of Cra's own here:
/// Chromium loads an unpacked one into the profile it was added to.
public struct DesktopExtensionList: Equatable, Sendable {
    /// One in a profile (cra_desktop's profile_extensions.cc).
    public struct Installed: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var version: String
        public var description: String?
        /// A PNG in base64.
        public var logo: String?
        public var on: Bool
        /// From the Chrome Web Store.
        public var store: Bool
        /// Where an unpacked one runs from.
        public var folder: String?
        /// Where another profile gets it from; none: it can't be shared.
        public var source: ExtensionSource? { ExtensionSource.of(id: id, fromWebStore: store, installsPackages: true) }
        public init(id: String, name: String, version: String = "1.0", description: String? = nil, logo: String? = nil, on: Bool = true, store: Bool = true, folder: String? = nil) {
            (self.id, self.name, self.version, self.description, self.logo, self.on, self.store, self.folder) = (id, name, version, description, logo, on, store, folder)
        }
    }

    /// One of Cra's, by its Chromium folder.
    public struct Profile: Codable, Equatable, Sendable {
        public var folder: String
        public var name: String
        public init(folder: String, name: String) { (self.folder, self.name) = (folder, name) }
    }

    public struct Row: Encodable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var version: String
        public var description: String?
        public var logo: String?
        /// Under it: which profiles have a shared one, and whose settings it uses.
        public var lines: [String]
        /// The profile whose own it is; none: it is shared.
        public var profile: String?
        /// A shared one's switch, for all its profiles.
        public var on: Bool?
        /// It can be shared.
        public var shares: Bool?
        /// A shared one's Profiles menu.
        public var menu: [Included]?
        /// Stop Sharing, off while more than one profile has it.
        public var stop: String?
        public var canStop: Bool?
    }

    public struct Included: Encodable, Equatable, Sendable {
        public var folder: String
        public var title: String
        public var on: Bool
        public var off: Bool?
    }

    public struct Section: Encodable, Equatable, Sendable {
        public var title: String
        public var rows: [Row]
    }

    /// Share across Profiles… (ShareAcrossProfilesSheet).
    public struct Sheet: Encodable, Equatable, Sendable {
        public var id: String
        public var home: String
        public var title: String
        public var message: String
        /// Its own profile first, always checked.
        public var profiles: [Included]
    }

    /// By profile folder; a profile that hasn't answered has none.
    public private(set) var found: [String: [Installed]] = [:]
    /// The switches as they were when last looked at, by folder.
    private var switches: [String: [String: Bool]] = [:]

    public init() {}

    public func ids(in profile: String) -> Set<String> { Set((found[profile] ?? []).map(\.id)) }
    public func has(_ id: String) -> Set<String> { Set(found.filter { $0.value.contains { $0.id == id } }.keys) }
    public func one(_ id: String, in profile: String? = nil) -> Installed? {
        if let profile { return found[profile]?.first { $0.id == id } }
        return found.sorted { $0.key < $1.key }.lazy.compactMap { $0.value.first { $0.id == id } }.first
    }
    /// The profiles that have it turned off.
    public func off(_ id: String) -> Set<String> { Set(found.filter { $0.value.contains { $0.id == id && !$0.on } }.keys) }

    /// A profile's, as the engine lists them. The extensions whose switch the person turned there since the last time.
    public mutating func take(_ list: [Installed], of profile: String) -> Set<String> {
        found[profile] = list
        let before = switches[profile] ?? [:], now = Dictionary(list.map { ($0.id, $0.on) }, uniquingKeysWith: { a, _ in a })
        switches[profile] = now
        return Set(now.filter { before[$0.key] ?? $0.value != $0.value }.keys)
    }

    /// Cra turns it there itself.
    public mutating func turned(_ id: String, _ on: Bool, in profile: String) {
        if let at = found[profile]?.firstIndex(where: { $0.id == id }) { found[profile]?[at].on = on }
        switches[profile]?[id] = on
    }

    /// Profiles of Cra's that are gone.
    public mutating func keep(_ profiles: [String]) {
        found = found.filter { profiles.contains($0.key) }
        switches = switches.filter { profiles.contains($0.key) }
    }

    // MARK: What Settings shows

    public func sections(_ shares: SharedExtensions, _ profiles: [Profile]) -> [Section] {
        let folders = profiles.map(\.folder), names = Dictionary(profiles.map { ($0.folder, $0.name) }, uniquingKeysWith: { a, _ in a })
        let items = Set(found.values.joined().map(\.id)).compactMap { id in one(id).map { ExtensionsLayout.Item(id: id, name: $0.name, installedByChrome: true, profiles: has(id)) } }
        return ExtensionsLayout.sections(items: items, shares: shares, allProfiles: folders, names: names).map { section in
            Section(title: section.title, rows: section.rows.compactMap { row in
                guard let it = one(row.id, in: row.profile) else { return nil }
                var made = Row(id: it.id, name: it.name, version: it.version, description: it.description.flatMap { $0.isEmpty ? nil : $0 }, logo: it.logo, lines: [], profile: row.profile)
                guard row.profile == nil else {
                    made.shares = it.source != nil && profiles.count > 1 ? true : nil
                    return made
                }
                made.lines = [shares.profilesLine(id: it.id, installedIn: has(it.id), allProfiles: folders, names: names)] + (ExtensionsLayout.homeLine(it.id, shares: shares, names: names).map { [$0] } ?? [])
                made.on = shares.isOn(it.id)
                let home = shares.home(of: it.id), inside = shares.profiles(of: it.id, allProfiles: folders)
                made.menu = profiles.map {
                    let on = inside.contains($0.folder)
                    return Included(folder: $0.folder, title: $0.folder == home ? L10n.tr("\($0.name) (its settings)") : $0.name, on: on,
                                    off: on && !shares.canExclude(it.id, profile: $0.folder, allProfiles: folders) ? true : nil)
                }
                let canStop = home == nil || shares.canStopSharing(it.id, allProfiles: folders)
                (made.canStop, made.stop) = (canStop, canStop ? L10n.tr("Stop Sharing") : L10n.tr("Stop Sharing (uncheck the other profiles first)"))
                return made
            })
        }
    }

    /// Profiles that have it already start checked.
    public func sheet(_ id: String, home: String, _ profiles: [Profile]) -> Sheet? {
        guard let it = one(id, in: home), it.source != nil, let own = profiles.first(where: { $0.folder == home }) else { return nil }
        let there = has(id)
        return Sheet(id: id, home: home, title: L10n.tr("Share “\(it.name)” across Profiles"),
                     message: L10n.tr("The profiles you check use \(own.name)’s settings and sign-in for it, and Cra installs it from the Chrome Web Store where it’s missing. Websites’ cookies and logins stay each profile’s own."),
                     profiles: ExtensionsLayout.shareChecklist(home: home, allProfiles: profiles.map(\.folder)).compactMap { folder in
                         profiles.first { $0.folder == folder }.map { .init(folder: folder, title: folder == home ? L10n.tr("\($0.name) (set up here)") : $0.name, on: folder == home || there.contains(folder), off: folder == home ? true : nil) }
                     })
    }

    // MARK: What it asks (ExtensionsPane's dialogs)

    /// "Share across Profiles…" for profiles that have their own install; nil when none has.
    public func askShare(_ id: String, home: String, with picked: [String], _ profiles: [Profile]) -> DesktopDialog? {
        let replaced = SharedExtensions.replacedInstalls(home: home, profiles: picked, installedIn: has(id))
        guard !replaced.isEmpty, let name = one(id, in: home)?.name else { return nil }
        let named = { (folder: String) in profiles.first { $0.folder == folder }?.name ?? folder }
        let list = SharedExtensions.joined(replaced.map(named)), own = named(home)
        return .init(title: L10n.tr("Use \(own)’s “\(name)” in \(list)?"),
                     message: replaced.count == 1
                         ? L10n.tr("\(list) has “\(name)” already, with its own settings and sign-in. While it’s shared, it uses \(own)’s instead. Websites’ cookies and logins stay each profile’s own.")
                         : L10n.tr("\(list) have “\(name)” already, with their own settings and sign-in. While it’s shared, they use \(own)’s instead. Websites’ cookies and logins stay each profile’s own."),
                     actions: [DialogAction(L10n.tr("Share")), .cancel])
    }

    /// A profile's checkmark put back; nil when it has none of its own.
    public func askInclude(_ id: String, home: String?, profile: Profile, _ profiles: [Profile]) -> DesktopDialog? {
        guard let home, has(id).contains(profile.folder), let name = one(id)?.name else { return nil }
        let own = profiles.first { $0.folder == home }?.name ?? home
        return .init(title: L10n.tr("Use \(own)’s “\(name)” in \(profile.name)?"),
                     message: L10n.tr("\(profile.name) has “\(name)” already, with its own settings and sign-in. While it’s shared, it uses \(own)’s instead."),
                     actions: [DialogAction(L10n.tr("Share")), .cancel])
    }

    public func askExclude(_ id: String, profile: Profile) -> DesktopDialog? {
        one(id).map { .init(title: L10n.tr("Remove “\($0.name)” from \(profile.name)?"), message: L10n.tr("It will be removed from that profile, with its data there. Its other profiles keep it."),
                            actions: [DialogAction(L10n.tr("Remove"), role: .destructive), .cancel]) }
    }

    public func askRemoveShared(_ id: String) -> DesktopDialog? {
        one(id).map { .init(title: L10n.tr("Remove “\($0.name)”?"), message: ExtensionRemoval.message(isShared: true, isCraCopy: false, profileCount: nil),
                            actions: [DialogAction(L10n.tr("Remove"), role: .destructive), .cancel]) }
    }

    // MARK: What the engine is told

    /// The shared extensions Chromium keeps installed, by profile, and whose storage each uses.
    public struct Told: Encodable, Equatable, Sendable {
        public struct Home: Encodable, Equatable, Sendable { public var home: String; public var profiles: [String] }
        public var managed: [String: [String]]
        public var storage: [String: Home]
    }
    public static func told(_ shares: SharedExtensions, folders: [String]) -> Told {
        .init(managed: shares.managedIDs(allProfiles: folders), storage: shares.storageHomes(allProfiles: folders).mapValues { .init(home: $0.home, profiles: $0.profiles) })
    }
}
