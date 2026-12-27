import CraCore
import Foundation

/// Settings ▸ Extensions (ExtensionsPane), and the extensions shared between profiles (ExtensionStore's part of SharedExtensions).
struct ExtensionsState: Encodable {
    var sections: [DesktopExtensionList.Section]
    var sheet: DesktopExtensionList.Sheet?
    /// What went wrong with the last one added.
    var problem: String?
}

extension Shared {
    /// Before Chromium opens a profile.
    func linkNativeHosts() {
        #if os(Linux)
        let env = ProcessInfo.processInfo.environment
        func absolute(_ key: String) -> String? { env[key].flatMap { $0.hasPrefix("/") ? $0 : nil } }
        let config = absolute("XDG_CONFIG_HOME") ?? (absolute("HOME") ?? NSHomeDirectory()) + "/.config"
        DesktopNativeHosts.link(into: AppPaths.chromiumCache.appendingPathComponent("NativeMessagingHosts", isDirectory: true),
                                from: DesktopNativeHosts.folders(config: config), leftOut: DesktopNativeHosts.leftOut(localAgents: false))
        #endif
    }

    var extensionProfiles: [DesktopExtensionList.Profile] {
        [.init(folder: "Default", name: store.profileName(nil))] + store.profiles.map { .init(folder: $0.directoryName, name: $0.name) }
    }
    private var folders: [String] { extensionProfiles.map(\.folder) }

    /// The engine lists the profile's again, and it gets what it is owed.
    func listExtensions(of folder: String) {
        tellEngine("listExtensions", title: awaits { [weak self] told in
            guard let self, folders.contains(folder), let list = try? JSONDecoder().decode([DesktopExtensionList.Installed].self, from: Data(told.utf8)) else { return }
            let turned = extensionList.take(list, of: folder)
            settle(shared: folder, turned: turned)
            guard !store.containerFolders.isEmpty else { return }
            pushShared()
            settleContainers()
        }, profile: folder)
    }

    func listExtensions(loadedOnly: Bool) {
        extensionList.keep(folders)
        for folder in folders where !loadedOnly || kept[folder] != nil { listExtensions(of: folder) }
        for folder in loadedContainers { listExtensions(ofContainer: folder) }
    }

    /// A profile, or a container's folder, has loaded: its shared ones are kept there, and it gets those it lacks.
    func shareExtensions(with folder: String) {
        guard !sharedExtensions.isEmpty || !store.containerFolders.isEmpty else { return }
        pushShared()
        if ChromiumProfileFolder.isContainer(folder) { listExtensions(ofContainer: folder) } else { listExtensions(of: folder) }
    }

    /// The person turned one on or off, added or removed one, perhaps on Chromium's own page.
    func extensionsChanged() {
        if windows.values.contains(where: { $0.settingsPage == .extensions }) || !sharedExtensions.isEmpty || !loadedContainers.isEmpty { listExtensions(loadedOnly: true) }
    }

    private func pushShared() {
        guard let json = try? encoder.encode(DesktopExtensionList.told(sharedExtensions, folders: folders, containers: store.containerFolders, containerExtensions(of: folders))) else { return }
        tellEngine("shareExtensions", text: String(decoding: json, as: UTF8.self))
    }

    private func save(shared next: SharedExtensions) {
        guard next != sharedExtensions else { return }
        sharedExtensions = next
        sharedFile.save(next)
        pushShared()
    }

    /// ExtensionStore.reconcileShared, then its switches.
    private func settle(shared folder: String, turned: Set<String>) {
        guard !sharedExtensions.isEmpty else { return }
        let installed = extensionList.ids(in: folder)
        var next = sharedExtensions
        next.settle(profile: folder, installed: installed)
        let plan = next.plan(profile: folder, installed: installed, refused: extensionRefusals)
        save(shared: next)
        for id in plan.uninstall {
            tellEngine("dropExtension", text: id, title: awaits { [weak self] wrong in if wrong.isEmpty { self?.listExtensions(of: folder) } }, profile: folder)
        }
        for id in plan.install where extensionList.one(id) != nil && extensionsAsked.insert("\(folder)/\(id)").inserted {
            add(id, to: folder) { [weak self] wrong in
                guard let self else { return }
                // The store's no stands until Cra starts again.
                if !wrong.isEmpty { extensionRefusals.refuse(folder: id, inProfile: folder) }
                listExtensions(of: folder)
            }
        }
        for id in sharedExtensions.shared.keys.sorted() where installed.contains(id) { follow(switchOf: id, turned: turned.contains(id) ? [folder] : []) }
    }

    /// One another profile has, put in `folder`'s; `came`: what went wrong, or "".
    func add(_ id: String, to folder: String, _ came: @escaping (String) -> Void) {
        guard id == UBlockOriginPackage.id else { return tellEngine("addExtension", text: id, title: awaits(came), profile: folder) }
        // A download that fails is no answer about the package: the next launch, or a change in Settings, tries again.
        UBlockOriginPackage.fetch { [weak self] file in
            guard let self else { return }
            guard let file else { extensionsAsked.remove("\(folder)/\(id)"); return }
            tellEngine("addPackage", text: id, title: awaits { UBlockOriginPackage.used(); came($0) }, profile: folder, json: file)
        }
    }

    /// A shared one is on, or off, in all its profiles.
    private func follow(switchOf id: String, turned: Set<String> = []) {
        var next = sharedExtensions
        let loaded = folders.filter { extensionList.ids(in: $0).contains(id) }
        let result = next.followSwitch(id, offIn: extensionList.off(id), changed: turned, loaded: loaded, allProfiles: folders)
        save(shared: next)
        for (folder, on) in result.apply.sorted(by: { $0.key < $1.key }) {
            extensionList.turned(id, on, in: folder)
            tellEngine("switchExtension", text: id, n: on ? 1 : 0, profile: folder)
        }
    }

    /// `change` made to what is shared, and followed in every profile that has loaded.
    func share(_ id: String, asksStoreAgain: Bool = false, _ change: (inout SharedExtensions) -> Void) {
        var next = sharedExtensions
        change(&next)
        if asksStoreAgain {
            extensionRefusals.forget(folder: id)
            extensionsAsked = extensionsAsked.filter { !$0.hasSuffix("/\(id)") }
        }
        save(shared: next)
        follow(switchOf: id)
        listExtensions(loadedOnly: true)
    }
}

extension Shell {
    var extensionsState: ExtensionsState? {
        guard settingsPage == .extensions else { return nil }
        let profiles = shared.extensionProfiles
        return .init(sections: shared.extensionList.sections(shared.sharedExtensions, profiles), sheet: sharingExtension.flatMap { shared.extensionList.sheet($0.id, home: $0.home, profiles) }, problem: extensionProblem)
    }

    /// `title` done to the extension `url`, in the profile `text`. "share" has the picked profiles in `text`, a line each.
    func run(extensionList command: ShellCommand) -> Bool {
        guard settingsPage == .extensions, let title = command.title else { return false }
        let profiles = shared.extensionProfiles, folders = profiles.map(\.folder)
        switch title {
        case "addFolder", "addFile":
            extensionProblem = nil
            let folder = store.profileDirectoryName(space: store.focusedSpaceID(window: window))
            shared.order(title == "addFile" ? "pickCrx" : "pickExtension", text: title == "addFile" ? "" : L10n.tr("Choose an unpacked extension folder (it holds manifest.json)."), title: shared.awaits { [weak self] wrong in
                self?.extensionProblem = wrong.isEmpty ? nil : wrong
                self?.shared.listExtensions(of: folder)
            }, in: window, profile: folder)
            return true
        case "manager":
            settingsPage = nil
            store.createTab(url: DesktopExtensions.managePage)
            return true
        case "closeSheet":
            sharingExtension = nil
            return true
        default: break
        }
        guard let id = command.url, shared.extensionList.one(id) != nil else { return false }
        let shares = shared.sharedExtensions
        switch title {
        case "remove":
            guard let folder = command.text else {
                guard shares.isShared(id), let asked = shared.extensionList.askRemoveShared(id) else { return false }
                return ask(asked) { [shared] n, _ in if n == 0 { shared.share(id) { $0.removeEverywhere(id, allProfiles: folders) } } }
            }
            guard folders.contains(folder) else { return false }
            settingsPage = nil
            open(page: ExtensionActionMenu.managePage(id: id), inProfile: store.profiles.first { $0.directoryName == folder }?.id)
        case "sheet":
            guard let home = command.text, !shares.isShared(id), shared.extensionList.sheet(id, home: home, profiles) != nil else { return false }
            sharingExtension = (id, home)
        case "share":
            guard let sharing = sharingExtension, sharing.id == id else { return false }
            let picked = (command.text ?? "").split(separator: "\n").map(String.init).filter(folders.contains)
            guard picked.contains(where: { $0 != sharing.home }) else { return false }
            sharingExtension = nil
            let share = { [shared] in shared.share(id, asksStoreAgain: true) { $0.share(id, from: sharing.home, with: picked, off: shared.extensionList.off(id).contains(sharing.home)) } }
            guard let asked = shared.extensionList.askShare(id, home: sharing.home, with: picked, profiles) else { share(); break }
            return ask(asked) { n, _ in if n == 0 { share() } }
        case "switch":
            guard shares.isShared(id), let on = command.on else { return false }
            shared.share(id) { $0.setOn(id, on) }
        case "include":
            guard shares.isShared(id), let on = command.on, let profile = profiles.first(where: { $0.folder == command.text }) else { return false }
            if on {
                let include = { [shared] in shared.share(id, asksStoreAgain: true) { $0.setIncluded(id, profile: profile.folder, true) } }
                guard let asked = shared.extensionList.askInclude(id, home: shares.home(of: id), profile: profile, profiles) else { include(); break }
                return ask(asked) { n, _ in if n == 0 { include() } }
            }
            guard shares.canExclude(id, profile: profile.folder, allProfiles: folders), let asked = shared.extensionList.askExclude(id, profile: profile) else { return false }
            return ask(asked) { [shared] n, _ in if n == 0 { shared.share(id) { $0.setIncluded(id, profile: profile.folder, false) } } }
        case "stop":
            guard shares.home(of: id) == nil || shares.canStopSharing(id, allProfiles: folders) else { return false }
            shared.share(id) { $0.stopSharing(id) }
        default: return false
        }
        return true
    }
}
