import CraCore
import Foundation

/// Tab containers (SidebarMenus.containerItems, ContainersPage, MainWindowController+SpaceContainers, ContainerLinkOpen): a tab's own cookies, in
/// a Chromium folder of the container's, which profileFolder(of:) names.
extension Shell {
    func containerMenu(of space: Space) -> DesktopContainers.Menu? {
        DesktopContainers.menu(profile: space.profileID, incognito: store.isIncognito(space: space.id), enabled: store.settings.tabContainersEnabled,
                               usual: space.defaultContainerID, in: store.tabContainers)
    }

    /// The space's menu has Default Container ▸.
    func offersDefaultContainer(_ space: Space) -> Bool { containerMenu(of: space).map { $0.off == nil && !$0.list.isEmpty } ?? false }

    /// `target`: one of the space's; nil: none, but for "newContainer", which makes one.
    func act(container name: String, on id: UUID, to target: UUID?) -> Bool {
        guard store.containerMenuRow(item: id) == .offered else { return false }
        let offered = store.containersForMenu(item: id)
        if name == "newContainer" {
            let next = DesktopContainers.next(after: offered.count, used: store.tabContainers)
            let made = store.addContainer(name: next.name, color: next.color, profileID: store.spaceID(ofItem: id).flatMap { store.space($0)?.profileID })
            store.setContainer(made.id, forTabs: [id])
            return true
        }
        guard target == nil || offered.contains(where: { $0.id == target }) else { return false }
        store.setContainer(target, forTabs: [id])
        return true
    }

    func setDefaultContainer(_ target: UUID?, of space: Space) -> Bool {
        guard offersDefaultContainer(space), target == nil || store.containers(forSpace: space.id).contains(where: { $0.id == target }) else { return false }
        store.setDefaultContainer(target, forSpace: space.id)
        return true
    }

    // MARK: Settings ▸ Containers

    var containersPage: DesktopContainers.Page? {
        guard settingsPage == .containers else { return nil }
        return DesktopContainers.page(profileRows.map { ($0.id, $0.name) }, containers: store.tabContainers)
    }

    /// `title` done to the container `id`, or "add" for the profile `id` (none: Default).
    func run(containers command: ShellCommand) -> Bool {
        guard settingsPage == .containers else { return false }
        if command.title == "add" {
            guard command.id == nil || store.profile(command.id) != nil else { return false }
            let own = SpaceContainerRule.containers(forProfile: command.id, in: store.tabContainers), next = DesktopContainers.next(after: own.count, used: own)
            store.addContainer(name: next.name, color: next.color, profileID: command.id)
            return true
        }
        guard var container = store.container(command.id) else { return false }
        switch command.title {
        case "colour":
            guard let color = command.text.flatMap(TabContainer.Color.init(rawValue:)) else { return false }
            container.color = color
            store.updateContainer(container)
        case "name":
            guard let name = command.text else { return false }
            container.name = name
            store.updateContainer(container)
        case "remove": store.removeContainer(container.id)
        case "clear":
            settingsPage = nil
            open(TabContainerRule.clearDataPage, in: container)
        default: return false
        }
        return true
    }

    /// In a tab of `container`, in a space on its profile, made when there is none.
    private func open(_ url: String, in container: TabContainer) {
        let from = store.isStandalone(window: window) ? store.lastNormalWindowID : window
        guard let space = store.spaceForContainerTab(window: from, containerProfile: container.profileID) else { return }
        let window = store.focusedSpaceID(window: from) == space ? from : shared.browserWindow(for: space)
        store.activeWindowID = window
        store.createTab(url: url, in: space, select: true, window: window, container: container.id)
        if window != self.window { shared.bring(window, from: self) }
    }

    // MARK: What is asked

    /// An `ext+container:` link of another program's, or of a page's.
    func offer(containerLink url: String) {
        let offer = DesktopContainers.offer(url, containers: store.tabContainers)
        ask(offer.dialog) { [weak self] n, _ in
            guard n == 0, let self, let link = offer.link else { return }
            // The list may have changed while the question was up.
            open(link.url, in: link.existing(in: store.tabContainers) ?? store.addContainer(name: link.name, color: link.colorForNew(among: store.tabContainers)))
        }
    }

    /// Once for a space with tabs in another profile's containers; a space not in view asks from the window in use.
    func settleContainers(active: Bool) {
        guard asking == nil, !store.isStandalone(window: window), let id = store.spaceToAskAboutContainers(window: window), let space = store.space(id),
              id == store.focusedSpaceID(window: window) || active else { return }
        let profile = store.containerTabsProfile(inSpace: id)
        let target = store.spaceForContainerTab(window: window, make: false, containerProfile: profile).flatMap { store.space($0)?.title }
        ask(DesktopContainers.question(space: space.title, profile: store.profileName(space.profileID), containerProfile: store.profileName(profile),
                                       tabs: store.containerTabs(inSpace: id).count, target: target)) { [weak self] n, _ in
            guard let self else { return }
            if n == 0 { store.moveContainerTabs(ofSpace: id, window: window) } else if n == 1 { store.keepContainerTabs(inSpace: id) }
        }
        store.containerQuestionAsked.insert(id)
        store.containerQuestionDue.remove(id)
    }
}

/// The profiles' extensions in the containers' folders, with a profile's data (ExtensionStore+Containers).
extension Shared {
    var loadedContainers: [String] { store.containerFolders.filter { kept[$0] != nil } }

    /// What the containers get, from the profiles that have answered, and the folders of the others.
    func containerExtensions(of profiles: [String]) -> DesktopContainers.Wanted {
        let others = profiles.filter { extensionList.found[$0] == nil }
        return DesktopContainers.wanted(listed: extensionList.found, onDisk: Dictionary(uniqueKeysWithValues: others.map {
            ($0, DesktopContainers.extensions(inProfileFolder: AppPaths.chromiumCache.appendingPathComponent($0, isDirectory: true)))
        }))
    }

    func listExtensions(ofContainer folder: String) {
        tellEngine("listExtensions", title: awaits { [weak self] told in
            guard let self, store.containerFolders.contains(folder), let list = try? JSONDecoder().decode([DesktopExtensionList.Installed].self, from: Data(told.utf8)) else { return }
            _ = containerExtensionList.take(list, of: folder)
            settle(container: folder)
        }, profile: folder)
    }

    /// After a change in a profile's.
    func settleContainers() {
        let folders = store.containerFolders
        containerExtensionList.keep(folders)
        var next = containerRecord
        if next.keep(only: Set(folders)) { save(containers: next) }
        for folder in loadedContainers { settle(container: folder) }
    }

    /// ExtensionStore.reconcileContainer.
    private func settle(container folder: String) {
        guard let holds = containerExtensionList.found[folder] else { return }
        let wanted = containerExtensions(of: extensionProfiles.map(\.folder))
        let plan = DesktopContainers.plan(containerRecord, container: folder, wanted, holds: holds,
                                          refused: wanted.has.filter { extensionRefusals.isRefused(folder: $0, inProfile: folder) })
        for id in plan.uninstall {
            tellEngine("dropExtension", text: id, title: awaits { [weak self] wrong in if wrong.isEmpty { self?.listExtensions(ofContainer: folder) } }, profile: folder)
        }
        for id in plan.turnOn + plan.turnOff {
            let on = plan.turnOn.contains(id)
            containerExtensionList.turned(id, on, in: folder)
            tellEngine("switchExtension", text: id, n: on ? 1 : 0, profile: folder)
        }
        for id in plan.install where extensionsAsked.insert("\(folder)/\(id)").inserted {
            let came = { [weak self] (wrong: String) in
                guard let self else { return }
                if !wrong.isEmpty { extensionRefusals.refuse(folder: id, inProfile: folder) }
                listExtensions(ofContainer: folder)
            }
            if let place = wanted.folders[id] { tellEngine("loadExtension", text: place, title: awaits(came), profile: folder) } else { add(id, to: folder, came) }
        }
        var next = containerRecord
        next.settle(container: folder, wanted: wanted.has, containerHas: Set(holds.map(\.id)).subtracting(plan.uninstall))
        save(containers: next)
    }

    private func save(containers next: ContainerExtensions) {
        guard next != containerRecord else { return }
        containerRecord = next
        containerFile.save(next)
    }
}
