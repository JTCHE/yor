import CraCore
import Foundation

/// Settings ▸ Sites installed as apps ▸ Apps… (InstalledAppsView.swift).
struct AppsState: Encodable {
    struct Row: Encodable { var name: String; var host: String }
    var rows: [Row]
}

/// What installing a page would make, from the engine (web_apps.cc).
private struct AppRead: Decodable { var name: String; var start: String; var icon: String? }
private struct AppTold: Decodable { var id: String; var name: String; var start: String; var scope: String }

// Sites installed as apps (InstallPageAsApp.swift, InstalledApps.swift): Chrome's web apps, on the page's profile.

extension Shared {
    /// Every profile's, again.
    func reloadApps() {
        for folder in ["Default"] + store.profiles.map(\.directoryName) {
            tellEngine("apps", title: awaits { [weak self] told in
                guard let self, let found = try? JSONDecoder().decode([AppTold].self, from: Data(told.utf8)) else { return }
                apps = InstalledWebApp.sorted(apps.filter { $0.profile != folder } + found.map { .init(id: $0.id, name: $0.name, startURL: $0.start, scope: $0.scope, profile: folder) })
            }, profile: folder)
        }
        let folders = Set(["Default"] + store.profiles.map(\.directoryName))
        apps.removeAll { !folders.contains($0.profile) }
    }
}

extension Shell {
    var appsState: AppsState? {
        settingsPage == .behavior && showsApps ? .init(rows: shared.apps.map { .init(name: $0.name, host: URL(string: $0.startURL)?.host ?? $0.startURL) }) : nil
    }

    /// The Mac's PageCommands.installApp: the engine reads the site, the sheet asks for the name, and the app opens at once.
    func installApp() {
        guard let page = shownPage else { return }
        let url = store.item(page)?.tab?.url ?? shownURL
        guard url.hasPrefix("http://") || url.hasPrefix("https://") else { return toast(L10n.tr("Only a Website Installs as an App")) }
        guard !store.isIncognito(item: page) else { return toast(L10n.tr("This Page Can’t Be Installed")) }
        let folder = store.profileDirectoryName(item: page)
        shared.tellEngine("prepareApp", id: page, title: shared.awaits { [weak self] told in
            guard let self else { return }
            guard let read = try? JSONDecoder().decode(AppRead.self, from: Data(told.utf8)) else { return toast(L10n.tr("This Page Can’t Be Installed")) }
            let icon = read.icon.flatMap { $0.isEmpty ? nil : $0 }
            let asks = ask(.installApp(WebAppName.suggested(title: read.name, url: read.start), icon: icon)) { [weak self] n, input in
                self?.finishInstall(page, as: n == 0 ? WebAppName.cleaned(input) : nil, in: folder)
            }
            if !asks { finishInstall(page, as: nil, in: folder) }
        })
    }

    private func finishInstall(_ page: UUID, as name: String?, in folder: String) {
        shared.tellEngine("finishApp", id: page, text: name ?? "", title: shared.awaits { [weak self] app in
            guard let self, let name else { return }
            guard !app.isEmpty else { return toast(L10n.tr("Couldn’t Install \(name)")) }
            toast(L10n.tr("Installed \(name)"))
            shared.tellEngine("launchApp", text: app, profile: folder)
            shared.reloadApps()
        })
    }

    /// `title`: "close", or "open" and "remove" the row `n`. From the engine, a link of an app's: false leaves it there.
    func run(apps command: ShellCommand) -> Bool {
        if command.do == .appLink {
            guard let url = command.url, let scope = command.text, WebAppLinks.destination(for: url, scope: scope, policy: store.settings.appLinks, newTab: false) == .cra else { return false }
            shared.openOutside(url, from: self)
            return true
        }
        if command.title == "close" { showsApps = false; return true }
        guard let n = command.n, shared.apps.indices.contains(n) else { return false }
        let app = shared.apps[n]
        switch command.title {
        case "open": shared.tellEngine("launchApp", text: app.id, profile: app.profile)
        case "remove": shared.tellEngine("removeApp", text: app.id, title: shared.awaits { [shared] _ in shared.reloadApps() }, profile: app.profile)
        default: return false
        }
        return true
    }
}
