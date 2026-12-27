import Foundation

/// Tab containers (TabContainer) on Windows and Linux: what the menus and Settings ▸ Containers show, and what is asked.
public enum DesktopContainers {
    /// One in a menu or a list, its dot's colour with it.
    public struct Entry: Encodable, Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var color: String
        public init(_ c: TabContainer) { (id, name, color) = (c.id, c.name, c.color.hex) }
    }

    /// A space's: what Move to Container ▸ and Default Container ▸ list. None in incognito.
    public struct Menu: Encodable, Equatable, Sendable {
        public var list: [Entry]
        /// The space's default one.
        public var usual: UUID?
        /// Settings ▸ Containers' switch is off: only a tab still in one has the row, to leave it.
        public var off: Bool?
    }

    public static func menu(profile: UUID?, incognito: Bool, enabled: Bool, usual: UUID?, in containers: [TabContainer]) -> Menu? {
        guard SpaceContainerRule.menuRow(spaceProfile: profile, incognito: incognito, enabled: enabled, inContainer: true) == .offered else { return nil }
        return .init(list: SpaceContainerRule.containers(forProfile: profile, in: containers).map(Entry.init),
                     usual: SpaceContainerRule.defaultContainer(usual, spaceProfile: profile, incognito: incognito, in: containers), off: enabled ? nil : true)
    }

    /// The name and colour of a profile's next one: the first colour none of `used` has.
    public static func next(after count: Int, used: [TabContainer]) -> (name: String, color: TabContainer.Color) {
        let colors = Set(used.map(\.color))
        return (L10n.tr("Container \(count + 1)"), TabContainer.Color.allCases.first { !colors.contains($0) } ?? .blue)
    }

    // MARK: Settings ▸ Containers

    /// ContainersPage: each profile's, under its name once there are profiles.
    public struct Page: Encodable, Equatable, Sendable {
        public struct Card: Encodable, Equatable, Sendable {
            /// None: Default's.
            public var profile: UUID?
            public var title: String?
            public var rows: [Entry]
            public var add: String
        }
        public struct Colour: Encodable, Equatable, Sendable { public var id: String; public var title: String; public var color: String }
        public var intro: String
        public var cards: [Card]
        public var colours: [Colour]
    }

    /// `profiles`: Default first, with no id.
    public static func page(_ profiles: [(id: UUID?, name: String)], containers: [TabContainer]) -> Page {
        .init(intro: L10n.tr("A tab in a container keeps its own cookies and site data, so you can be signed in to two accounts of one site side by side. Right-click a tab and choose Move to Container; links and pop-ups it opens stay in its container. To open a space’s new tabs in one, right-click the space and choose Default Container. Each profile has its own containers, and a space lists its profile’s."),
              cards: profiles.map { profile in
                  .init(profile: profile.id, title: profiles.count > 1 ? profile.name : nil,
                        rows: SpaceContainerRule.containers(forProfile: profile.id, in: containers).map(Entry.init), add: L10n.tr("Add Container to \(profile.name)"))
              },
              colours: TabContainer.Color.allCases.map { .init(id: $0.rawValue, title: title($0), color: $0.hex) })
    }

    static func title(_ color: TabContainer.Color) -> String {
        switch color {
        case .blue: L10n.tr("Blue")
        case .turquoise: L10n.tr("Turquoise")
        case .green: L10n.tr("Green")
        case .yellow: L10n.tr("Yellow")
        case .orange: L10n.tr("Orange")
        case .red: L10n.tr("Red")
        case .pink: L10n.tr("Pink")
        case .purple: L10n.tr("Purple")
        }
    }

    // MARK: What is asked

    /// SpaceContainerRule.question, its message in whole sentences for the translations: tabs of `space` are in another profile's containers.
    public static func question(space: String, profile: String, containerProfile: String, tabs: Int, target: String?) -> DesktopDialog {
        let message = switch (tabs == 1, target) {
        case (true, let to?): L10n.tr("1 tab in “\(space)” is in a container of \(containerProfile), but “\(space)” uses the \(profile) profile. Move it to “\(to)”, a space on \(containerProfile), to keep its container and sign-ins, or keep it here: it leaves its container and loads again with \(profile)’s sign-ins.")
        case (true, nil): L10n.tr("1 tab in “\(space)” is in a container of \(containerProfile), but “\(space)” uses the \(profile) profile. Move it to a new space on \(containerProfile) to keep its container and sign-ins, or keep it here: it leaves its container and loads again with \(profile)’s sign-ins.")
        case (false, let to?): L10n.tr("\(tabs) tabs in “\(space)” are in containers of \(containerProfile), but “\(space)” uses the \(profile) profile. Move them to “\(to)”, a space on \(containerProfile), to keep their containers and sign-ins, or keep them here: they leave their containers and load again with \(profile)’s sign-ins.")
        case (false, nil): L10n.tr("\(tabs) tabs in “\(space)” are in containers of \(containerProfile), but “\(space)” uses the \(profile) profile. Move them to a new space on \(containerProfile) to keep their containers and sign-ins, or keep them here: they leave their containers and load again with \(profile)’s sign-ins.")
        }
        let asked = SpaceContainerRule.question(space: space, profile: profile, containerProfile: containerProfile, tabs: tabs, target: target)
        return .init(title: asked.title, message: message, actions: [DialogAction(asked.move), DialogAction(asked.keep, role: .secondary)])
    }

    /// ContainerLinkOpen.offer: what an `ext+container:` link asks, and the link when it can be opened.
    public static func offer(_ link: String, containers: [TabContainer]) -> (dialog: DesktopDialog, link: ContainerLink?) {
        guard let parsed = ContainerLink.parse(link) else {
            return (.init(title: L10n.tr("Cra Can’t Open This Container Link"), message: L10n.tr("It needs a container name and a web page (http or https).")), nil)
        }
        let existing = parsed.existing(in: containers), site = URL(string: parsed.url)?.host ?? parsed.url
        return (.init(title: L10n.tr("Open \(site) in “\(existing?.name ?? parsed.name)”?"),
                      message: existing.map { L10n.tr("Another app asked to open \(parsed.url) in the “\($0.name)” container, with its sign-ins.") }
                          ?? L10n.tr("Another app asked to open \(parsed.url) in a new container named “\(parsed.name)”. Cra makes it for this page."),
                      actions: [DialogAction(L10n.tr("Open")), .cancel]), parsed)
    }

    // MARK: Its extensions

    /// What a container's folder gets of the profiles' extensions (ContainerExtensions). `listed`: what each profile that has
    /// loaded holds; `onDisk`: what the others keep in their folders, whose switches nobody knows yet.
    public struct Wanted: Equatable, Sendable {
        public var has: Set<String>
        public var off: Set<String>
        /// Those whose switch is known in every profile that has them.
        public var sure: Set<String>
        /// By profile folder, for whose data each uses.
        public var installedIn: [String: Set<String>]
        /// Where those that are no store's run from.
        public var folders: [String: String] = [:]
        /// Every profile has said what it holds: a folder's extension is nowhere on the disk to be found by.
        public var all = true
    }

    public static func wanted(listed: [String: [DesktopExtensionList.Installed]], onDisk: [String: Set<String>]) -> Wanted {
        let unlisted = onDisk.filter { listed[$0.key] == nil }
        let has = listed.mapValues { Set($0.filter { $0.source != nil || $0.folder != nil }.map(\.id)) }.merging(unlisted) { a, _ in a }
        let folders = Dictionary(listed.sorted { $0.key < $1.key }.flatMap(\.value).compactMap { one in one.store ? nil : one.folder.map { (one.id, $0) } }, uniquingKeysWith: { a, _ in a })
        let all = ContainerExtensions.wanted(profileHas: has, profileOff: listed.mapValues { Set($0.filter { !$0.on }.map(\.id)) })
        var installedIn: [String: Set<String>] = [:]
        for (folder, ids) in has { for id in ids { installedIn[id, default: []].insert(folder) } }
        return .init(has: all.has, off: all.off, sure: all.has.subtracting(unlisted.values.reduce(into: []) { $0.formUnion($1) }), installedIn: installedIn,
                     folders: folders, all: unlisted.isEmpty)
    }

    /// ContainerExtensions.plan, without a switch nobody is sure of.
    public static func plan(_ record: ContainerExtensions, container folder: String, _ wanted: Wanted, holds: [DesktopExtensionList.Installed], refused: Set<String>) -> ContainerExtensions.Plan {
        var plan = record.plan(container: folder, wanted: wanted.has, wantedOff: wanted.off, containerHas: Set(holds.map(\.id)),
                               containerOff: Set(holds.filter { !$0.on }.map(\.id)), refused: refused)
        plan.turnOn.removeAll { !wanted.sure.contains($0) }
        plan.turnOff.removeAll { !wanted.sure.contains($0) }
        if !wanted.all {
            let ofFolders = Set(holds.filter { !$0.store }.map(\.id))
            plan.uninstall.removeAll { ofFolders.contains($0) }
        }
        return plan
    }

    /// The Web Store extensions a profile's folder keeps: a folder each under Extensions, with a version in it.
    public static func extensions(inProfileFolder folder: URL) -> Set<String> {
        let at = folder.appendingPathComponent("Extensions", isDirectory: true), files = FileManager.default
        return Set(((try? files.contentsOfDirectory(atPath: at.path)) ?? []).filter { id in
            id.count == 32 && id.allSatisfy { ("a"..."p").contains($0) } && (try? files.contentsOfDirectory(atPath: at.appendingPathComponent(id).path))?.isEmpty == false
        })
    }
}

extension DesktopExtensionList {
    /// `told` with the containers' folders: Chrome keeps there what the profiles have, with a profile's data.
    public static func told(_ shares: SharedExtensions, folders: [String], containers: [String], _ wanted: DesktopContainers.Wanted) -> Told {
        guard !containers.isEmpty else { return told(shares, folders: folders) }
        let homes = ContainerExtensions.storageHomes(base: shares.storageHomes(allProfiles: folders), installedIn: wanted.installedIn, profiles: folders, folders: containers)
        return .init(managed: ContainerExtensions.managedIDs(base: shares.managedIDs(allProfiles: folders), wanted: wanted.has, folders: containers),
                     storage: homes.mapValues { .init(home: $0.home, profiles: $0.profiles) })
    }
}
